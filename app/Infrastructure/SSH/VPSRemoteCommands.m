#import "VPSRemoteCommands.h"
#import "VPSSSHError.h"
#import <errno.h>

NSString * const VPSLogsFailureMarker = @"VPSC_LOGS_FAILED";
NSString * const VPSMetricsCommand = @"sh -s";
NSString * const VPSMetricsScript =
    @"LC_ALL=C; export LC_ALL\n"
    @"printf 'VPSC1|hostname|%s\\n' \"$(hostname)\"\n"
    @"printf 'VPSC1|uptime|%s\\n' \"$(awk '{print int($1)}' /proc/uptime)\"\n"
    @"printf 'VPSC1|load|%s\\n' \"$(awk '{print $1}' /proc/loadavg)\"\n"
    @"awk '/^MemTotal:/{t=$2}/^MemAvailable:/{a=$2;seen=1}/^MemFree:/{f=$2}/^Buffers:/{b=$2}/^Cached:/{c=$2}END{if(!seen)a=f+b+c;if(a>t)a=t;printf \"VPSC1|memory|%.0f|%.0f\\n\",(t-a)*1024,t*1024}' /proc/meminfo\n"
    @"df -Pk / | awk 'NR==2{printf \"VPSC1|disk|%.0f|%.0f|%s\\n\",$3*1024,$2*1024,$5}'\n"
    @"if command -v docker >/dev/null 2>&1; then\n"
    @"  if docker_rows=$(docker ps -a --format 'VPSC1|container|{{.Names}}|{{.Status}}' 2>/dev/null); then\n"
    @"    printf '%s\\n' \"$docker_rows\" | awk 'NR<=40'\n"
    @"    printf 'VPSC1|docker|available\\n'\n"
    @"  elif command -v sudo >/dev/null 2>&1 && sudo -n docker info >/dev/null 2>&1 && docker_rows=$(sudo -n docker ps -a --format 'VPSC1|container|{{.Names}}|{{.Status}}' 2>/dev/null); then\n"
    @"    printf '%s\\n' \"$docker_rows\" | awk 'NR<=40'\n"
    @"    printf 'VPSC1|docker|available\\n'\n"
    @"  else printf 'VPSC1|docker|permission\\n'; fi\n"
    @"else printf 'VPSC1|docker|missing\\n'; fi\n"
    @"if command -v systemctl >/dev/null 2>&1; then\n"
    @"  if service_rows=$(systemctl list-units --type=service --all --no-legend --no-pager 2>/dev/null); then service_cmd=systemctl\n"
    @"  elif command -v sudo >/dev/null 2>&1 && service_rows=$(sudo -n systemctl list-units --type=service --all --no-legend --no-pager 2>/dev/null); then service_cmd='sudo -n systemctl'\n"
    @"  else service_rows=; service_cmd=unavailable; fi\n"
    @"  if [ \"$service_cmd\" != unavailable ]; then\n"
    @"    printf 'VPSC1|services|available\\n'\n"
    @"    printf '%s\\n' \"$service_rows\" | awk '\n"
    @"      function system_unit(u) { return (u ~ /^(systemd-|snapd\\.|cloud-|apt-|initrd-|modprobe@|getty@|serial-getty@|user@|user-runtime-dir@|rpc-|lvm2-|e2scrub|plymouth-)/ || u ~ /^(apparmor|apport|blk-availability|containerd|console-setup|cron|dbus|dm-event|docker|dmesg|finalrd|fstrim|fwupd|grub-common|iscsid|keyboard-setup|kmod-static-nodes|ldconfig|logrotate|man-db|multipathd|netfilter-persistent|netplan-ovs-cleanup|networkd-dispatcher|nfs-utils|open-iscsi|open-vm-tools|polkit|pollinate|rescue|rsyslog|secureboot-db|ssh|sysstat|tpm-udev|ua-|ubuntu-advantage|udisks2|unattended-upgrades|update-notifier|uuidd|vgauth|warp-svc|unified-monitoring-agent)/) }\n"
    @"      { if ($1 ~ /\\.service$/) { unit=$1; load=$2; state=$3 } else if ($2 ~ /\\.service$/) { unit=$2; load=$3; state=$4 } else next; if (load == \"not-found\") next; if (system_unit(unit)) { if (system_count++ >= 80) next; group=\"system\" } else { if (application_count++ >= 80) next; group=\"application\" }; printf \"VPSC1|service|%s|%s|%s\\n\",group,unit,state }'\n"
    @"  else printf 'VPSC1|services|unavailable\\n'; fi\n"
    @"else printf 'VPSC1|services|unavailable\\n'; fi\n";

NSString *VPSBuildActionScript(NSDictionary *request, NSError **error) {
    NSString *kind = [request[@"kind"] isKindOfClass:[NSString class]] ? request[@"kind"] : @"";
    NSString *action = [request[@"action"] isKindOfClass:[NSString class]] ? request[@"action"] : @"";
    NSString *target = [request[@"target"] isKindOfClass:[NSString class]] ? request[@"target"] : @"";
    NSCharacterSet *safeCharacters = [NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_.@:-"];
    NSCharacterSet *invalidCharacters = [safeCharacters invertedSet];
    BOOL validKind = [kind isEqualToString:@"container"] || [kind isEqualToString:@"service"];
    BOOL validAction = [@[@"start", @"stop", @"restart"] containsObject:action];
    BOOL validTarget = target.length > 0 && target.length <= 128 && ![target hasPrefix:@"-"] && [target rangeOfCharacterFromSet:invalidCharacters].location == NSNotFound;
    if (!validKind || !validAction || !validTarget) {
        if (error) *error = VPSMakeError(EINVAL, @"Acción o nombre de recurso no válido.");
        return nil;
    }

    if ([kind isEqualToString:@"container"]) {
        NSString *operation = action;
        if ([action isEqualToString:@"restart"] || [action isEqualToString:@"stop"]) {
            operation = [NSString stringWithFormat:@"%@ --time 10", action];
        }
        return [NSString stringWithFormat:
                @"set -eu\n"
                @"docker_cmd() { if docker info >/dev/null 2>&1; then docker \"$@\"; else sudo -n docker \"$@\"; fi; }\n"
                @"docker_cmd %@ '%@'\n"
                @"state=$(docker_cmd inspect --format '{{.State.Status}}' '%@')\n"
                @"printf 'VPSC1|action|container|%%s\\n' \"$state\"\n",
                operation, target, target];
    }

    NSString *runService = @"if [ \"$(id -u)\" -eq 0 ]; then systemctl %@ '%@'; else sudo -n systemctl %@ '%@'; fi\n";
    NSString *readState = @"if [ \"$(id -u)\" -eq 0 ]; then systemctl is-active '%@' || true; else sudo -n systemctl is-active '%@' || true; fi\n";
    return [NSString stringWithFormat:@"set -eu\n%@state=$(%@)\nprintf 'VPSC1|action|service|%%s\\n' \"$state\"\n",
            [NSString stringWithFormat:runService, action, target, action, target],
            [NSString stringWithFormat:readState, target, target]];
}

NSString *VPSBuildLogsScript(NSString *target, NSError **error) {
    NSCharacterSet *safeCharacters = [NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_.@:-"];
    NSCharacterSet *invalidCharacters = [safeCharacters invertedSet];
    if (!target.length || target.length > 128 || [target hasPrefix:@"-"] || [target rangeOfCharacterFromSet:invalidCharacters].location != NSNotFound) {
        if (error) *error = VPSMakeError(EINVAL, @"Nombre de contenedor no válido.");
        return nil;
    }
    return [NSString stringWithFormat:
            @"set -eu\n"
            @"if docker info >/dev/null 2>&1; then mode=direct; "
            @"elif command -v sudo >/dev/null 2>&1 && sudo -n docker info >/dev/null 2>&1; then mode=sudo; "
            @"else echo 'Docker no está accesible para el usuario SSH ni mediante sudo -n.' >&2; exit 77; fi\n"
            @"docker_cmd() { if [ \"$mode\" = direct ]; then docker \"$@\"; else sudo -n docker \"$@\"; fi; }\n"
            @"{ docker_cmd logs --timestamps --tail 100 --since 1h '%@' 2>&1 || printf '%%s\\n' '%@' >&2; } | tail -c 32768\n",
            target, VPSLogsFailureMarker];
}
