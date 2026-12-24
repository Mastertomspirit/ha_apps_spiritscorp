#!/usr/bin/env bashio

# Copyright (C) 2026 TheSpirit@Spiritscorp
#
# This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.

# =====================================================================
# Home Assistant App Startup Entrypoint: Grafana Mimir
# Repository: https://github.com/mastertomspirit/ha_apps_spiritscorp
# =====================================================================

set -Eeuo pipefail

# shellcheck source=mimir/rootfs/usr/local/lib/mimir/common.sh
source /usr/local/lib/mimir/common.sh
# shellcheck source=mimir/rootfs/usr/local/lib/mimir/config.sh
source /usr/local/lib/mimir/config.sh
# shellcheck source=mimir/rootfs/usr/local/lib/mimir/nginx.sh
source /usr/local/lib/mimir/nginx.sh
# shellcheck source=mimir/rootfs/usr/local/lib/mimir/start.sh
source /usr/local/lib/mimir/start.sh

mimir_load_options
mimir_prepare_config
mimir_validate_tls
mimir_validate_config
mimir_configure_nginx
mimir_start
