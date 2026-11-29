# Core
alias t='talosctl'

# Get Resources (tget*)
alias tget='talosctl get'
alias tgetm='talosctl get members'      # Cluster members (like kubectl get nodes)
alias tgetn='talosctl get nodename'     # Node name
alias tgets='talosctl get services'      # Service status (alias for 'service')
alias tgetd='talosctl get disks'         # Disk inventory
alias tgeta='talosctl get addresses'     # Network addresses
alias tgetr='talosctl get rd'            # List all available resource definitions

# Health & Status
alias th='talosctl health'
alias thealth='talosctl health'          # Explicit alias
alias tver='talosctl version --client'   # Client version

# Logs & Debugging
alias tlogs='talosctl logs'
alias tdmesg='talosctl dmesg'
alias tprocs='talosctl processes'        # Process list (like ps)
alias tstats='talosctl stats'            # Container stats

# Configuration
alias tconf='talosctl config info'       # Show current context/endpoints
alias tctx='talosctl config contexts'    # List contexts
alias tsetnode='talosctl config node'    # Set default node

# Lifecycle & Operations
alias tup='talosctl upgrade'
alias treset='talosctl reset'
alias tboot='talosctl bootstrap'
alias tapply='talosctl apply-config'

# File Operations
alias tls='talosctl list'                # List files (like ls)
alias tread='talosctl read'              # Read a file (like cat)
alias tcopy='talosctl copy'              # Copy files (like scp)