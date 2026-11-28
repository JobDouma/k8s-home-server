# Core
alias t='talosctl'

# Get Resources
alias tget='talosctl get'
alias tgetm='talosctl get members'
alias tgetn='talosctl get nodename'
alias tgets='talosctl get services'
alias tgetd='talosctl get disks'
alias tgeta='talosctl get addresses'
alias tgetr='talosctl get rd'

# Health & Status
alias th='talosctl health'
alias thealth='talosctl health'
alias tver='talosctl version --client'

# Logs & Debugging
alias tlogs='talosctl logs'
alias tdmesg='talosctl dmesg'
alias tprocs='talosctl processes'
alias tstats='talosctl stats'

# Configuration
alias tconf='talosctl config info'
alias tctx='talosctl config contexts'
alias tsetnode='talosctl config node'

# Lifecycle & Operations
alias tup='talosctl upgrade'
alias treset='talosctl reset'
alias tboot='talosctl bootstrap'
alias tapply='talosctl apply-config'

# File Operations
alias tls='talosctl list'
alias tread='talosctl read'
alias tcopy='talosctl copy'
