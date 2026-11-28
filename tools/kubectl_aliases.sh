# Core
alias k='kubectl'
alias kg='kubectl get'
alias kd='kubectl describe'
alias kdel='kubectl delete'
alias kl='kubectl logs'
alias kex='kubectl exec -it'
alias ka='kubectl apply -f'

# Get resources
alias kgp='kubectl get pods'
alias kgs='kubectl get svc'
alias kgn='kubectl get nodes'
alias kgd='kubectl get deploy'
alias kgcm='kubectl get configmaps'
alias kgsec='kubectl get secrets'
alias kgi='kubectl get ingress'
alias kgns='kubectl get namespaces'

# Advanced Get
alias kgpa='kubectl get pods --all-namespaces'
alias kgpw='kubectl get pods -o wide'
alias kgpy='kubectl get pods -o yaml'
alias kgpy='kubectl get pods -o yaml' # YAML output for pods
alias kgy='kubectl get -o yaml'       # YAML output for any resource
alias kgw='kubectl get -o wide'       # Wide output for any resource

# Namespace & Context Management
alias kns='kubectl config set-context --current --namespace'
alias kctx='kubectl config current-context'

# Other Useful Commands
alias kaf='kubectl apply -f'
alias kpf='kubectl port-forward'
alias ktop='kubectl top'
alias ktopn='kubectl top nodes'
alias ktopp='kubectl top pods'
alias krestart='kubectl rollout restart deployment'


# echo "source tools/kubectl_aliases.sh" >> ~/.zshrc
# source ~/.zshrc