// SPDX-License-Identifier: GPL-2.0-or-later
#include <cpu_func.h>
#include <command.h>
#include <console.h>
#include <dm.h>
#include <env.h>
#include <linux/delay.h>
#include <linux/errno.h>
#include <linux/string.h>
#include <net.h>
#include <time.h>

#include "standalone_abi.h"

static struct udevice *standalone_eth;

static int standalone_open(unsigned char mac[6])
{
	struct udevice *dev;
	struct eth_pdata *pdata;
	int ret;

	if (standalone_eth)
		return -EBUSY;
	/* The MT7986 R3 SD profile exposes the MT7531 CPU link as eth0. */
	dev = eth_get_dev_by_name("eth0");
	if (!dev)
		return -ENODEV;
	pdata = dev_get_plat(dev);
	if (!is_valid_ethaddr(pdata->enetaddr))
		return -EINVAL;
	ret = eth_get_ops(dev)->start(dev);
	if (ret)
		return ret;
	memcpy(mac, pdata->enetaddr, 6);
	standalone_eth = dev;
	return 0;
}

static int standalone_rx(unsigned char *dst, unsigned int capacity)
{
	struct udevice *dev = standalone_eth;
	unsigned char *packet;
	int len;

	if (!dev)
		return -ENODEV;
	len = eth_get_ops(dev)->recv(dev, 0, &packet);
	if (len == -EAGAIN || !len)
		return 0;
	if (len < 0)
		return len;
	if (len <= STANDALONE_FRAME_MAX && len <= capacity)
		memcpy(dst, packet, len);
	eth_get_ops(dev)->free_pkt(dev, packet, len);
	return (len > STANDALONE_FRAME_MAX || len > capacity) ? -EMSGSIZE : len;
}

static int standalone_tx(const unsigned char *src, unsigned int length)
{
	if (!standalone_eth)
		return -ENODEV;
	if (length < 14 || length > STANDALONE_FRAME_MAX)
		return -EINVAL;
	/* MediaTek copies the frame into its DMA ring before returning. */
	return eth_get_ops(standalone_eth)->send(standalone_eth, (void *)src, length);
}

static void standalone_close(void)
{
	if (standalone_eth) {
		eth_get_ops(standalone_eth)->stop(standalone_eth);
		standalone_eth = NULL;
	}
}

static uint32_t standalone_millis(void)
{
	return get_timer(0);
}

static int standalone_poll_console(void)
{
	udelay(100);
	return ctrlc();
}

static void standalone_log(const char *text)
{
	puts(text);
}

static const struct standalone_api api = {
	.magic = STANDALONE_API_MAGIC,
	.version = STANDALONE_API_VERSION,
	.size = sizeof(api),
	.net_open = standalone_open,
	.net_rx = standalone_rx,
	.net_tx = standalone_tx,
	.net_close = standalone_close,
	.now_ms = standalone_millis,
	.poll_console = standalone_poll_console,
	.log = standalone_log,
};

static int do_standaloneapi(struct cmd_tbl *cmdtp, int flag, int argc,
			char *const argv[])
{
	/* The SD load precedes this command, and go follows it. */
	invalidate_icache_all();
	return env_set_hex("standalone_api_addr", (ulong)&api) ? CMD_RET_FAILURE : 0;
}

U_BOOT_CMD(standaloneapi, 1, 0, do_standaloneapi,
	   "publish the OpenLepus standalone ABI address", "");
