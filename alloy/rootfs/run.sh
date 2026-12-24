#!/usr/bin/env bashio

# Copyright (C) 2026 TheSpirit@Spiritscorp
#
# This program is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.

# =====================================================================
# Home Assistant App Startup Entrypoint: Grafana Alloy
# Repository: https://github.com/mastertomspirit/ha_apps_spiritscorp
# =====================================================================

set -Eeuo pipefail

# shellcheck source=alloy/rootfs/usr/local/lib/alloy/common.sh
source "/usr/local/lib/alloy/common.sh"
# shellcheck source=alloy/rootfs/usr/local/lib/alloy/alloy_base.sh
source "/usr/local/lib/alloy/alloy_base.sh"
# shellcheck source=alloy/rootfs/usr/local/lib/alloy/alloy_auth.sh
source "/usr/local/lib/alloy/alloy_auth.sh"
# shellcheck source=alloy/rootfs/usr/local/lib/alloy/alloy_metrics.sh
source "/usr/local/lib/alloy/alloy_metrics.sh"
# shellcheck source=alloy/rootfs/usr/local/lib/alloy/alloy_logs.sh
source "/usr/local/lib/alloy/alloy_logs.sh"
# shellcheck source=alloy/rootfs/usr/local/lib/alloy/alloy_otlp_receiver.sh
source "/usr/local/lib/alloy/alloy_otlp_receiver.sh"
# shellcheck source=alloy/rootfs/usr/local/lib/alloy/alloy_traces.sh
source "/usr/local/lib/alloy/alloy_traces.sh"
# shellcheck source=alloy/rootfs/usr/local/lib/alloy/config.sh
source "/usr/local/lib/alloy/config.sh"
# shellcheck source=alloy/rootfs/usr/local/lib/alloy/modules.sh
source "/usr/local/lib/alloy/modules.sh"
# shellcheck source=alloy/rootfs/usr/local/lib/alloy/start.sh
source "/usr/local/lib/alloy/start.sh"

alloy_load_options
alloy_prepare_config
print_startup_banner
create_log_pipeline
alloy_validate_config
alloy_start
