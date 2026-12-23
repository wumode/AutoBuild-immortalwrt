#!/bin/bash
#
# https://github.com/P3TERX/Actions-OpenWrt
# File name: diy-part2.sh
# Description: OpenWrt DIY script part 2 (After Update feeds)
#
# Copyright (c) 2019-2024 P3TERX <https://p3terx.com>
#
# This is free software, licensed under the MIT License.
# See /LICENSE for more information.
#
# 2026-12 适配 immortalwrt openwrt-25.12:
#   - 不再替换 feeds 中的 golang（原脚本固定 23.x，无法编译 25.12 的新软件包）
#   - 不再克隆 xuanranran 的 luci-app-adguardhome（25.12 feeds 已自带适配版本）
#   - 保留 sbwml 的 luci-app-mosdns(v5)/mosdns/v2ray-geodata 与 zzsj0928 的 pushbot
#   - 预置 OpenClash 的 mihomo 内核，避免首次使用时代理未通导致在线下载失败

set -e

if [ ! -f rules.mk ]; then
	echo "ERROR: 请在 openwrt 源码根目录执行本脚本" >&2
	exit 1
fi

# 移除要替换的包（同时清理 feeds install 生成的软链接）
rm -rf feeds/packages/net/v2ray-geodata \
	feeds/packages/net/mosdns \
	package/feeds/packages/v2ray-geodata \
	package/feeds/packages/mosdns \
	package/mosdns \
	package/v2ray-geodata \
	package/luci-app-pushbot

# 添加额外插件
# mosdns + luci-app-mosdns (sbwml)
git clone --depth=1 -b v5 https://github.com/sbwml/luci-app-mosdns package/mosdns
git clone --depth=1 https://github.com/sbwml/v2ray-geodata package/v2ray-geodata

# pushbot
git clone --depth=1 https://github.com/zzsj0928/luci-app-pushbot package/luci-app-pushbot

# 修改默认IP
sed -i 's/192.168.1.1/192.168.0.1/g' package/base-files/files/bin/config_generate

# 修改默认主题
sed -i "s/luci-theme-bootstrap/luci-theme-argon/g" feeds/luci/collections/luci-light/Makefile

# 预置 OpenClash 的 mihomo 内核（否则首次使用需在线下载，代理未通时容易卡死）
MIHOMO_VER="v1.19.35"
MIHOMO_FILE="mihomo-linux-amd64-compatible-${MIHOMO_VER}.gz"
CORE_DIR="files/etc/openclash/core"
CORE_BIN="$CORE_DIR/clash_meta"
mkdir -p "$CORE_DIR"

if [ -s "$CORE_BIN" ]; then
	chmod 0755 "$CORE_BIN"
	echo "OpenClash core already present at $CORE_BIN"
else
	rm -f "$CORE_DIR/clash_meta.gz"
	for url in \
		"https://github.com/MetaCubeX/mihomo/releases/download/${MIHOMO_VER}/${MIHOMO_FILE}" \
		"https://gh-proxy.com/https://github.com/MetaCubeX/mihomo/releases/download/${MIHOMO_VER}/${MIHOMO_FILE}"; do
		if curl -fL --connect-timeout 15 --retry 3 -m 600 -o "$CORE_DIR/clash_meta.gz" "$url"; then
			break
		fi
	done

	if [ -s "$CORE_DIR/clash_meta.gz" ] && gzip -t "$CORE_DIR/clash_meta.gz" 2>/dev/null; then
		gzip -dc "$CORE_DIR/clash_meta.gz" > "$CORE_BIN"
		rm -f "$CORE_DIR/clash_meta.gz"
		chmod 0755 "$CORE_BIN"
		echo "OpenClash core (mihomo ${MIHOMO_VER}) pre-placed at $CORE_BIN"
	else
		rm -f "$CORE_DIR/clash_meta.gz"
		echo "WARNING: failed to download mihomo core, OpenClash will need to download it at runtime" >&2
	fi
fi
