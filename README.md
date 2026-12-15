# OrionLogistics : infrastructure as code

Projet de fin de module Ansible et Terraform, réalisé en binôme par
Mouhamadou N'DIAYE et NOM_DU_BINOME.

## 1. Présentation

OrionLogistics propose un site de suivi de colis. Ses serveurs ont été
installés à la main, donc ils sont tous différents et chaque mise en
production est risquée. L'objectif du projet est de décrire toute
l'infrastructure sous forme de code, pour pouvoir la reconstruire à
l'identique.

Nous avons séparé le travail en deux :
- **Terraform** crée les machines virtuelles ;
- **Ansible** les configure et déploie l'application.

Nous avons commencé par Terraform, car Ansible a besoin de machines
existantes et le sujet interdit de les préparer à la main.

## 2. Architecture

```
            Utilisateurs
                 |
                 v
        lb1 (HAProxy, port 80)
          /      |       \
         v       v        v
      web1     web2 ... webN   (Nginx + PHP-FPM)
          \      |       /
           v     v      v
     db1 (MariaDB, port 3306 interne)
```

| Environnement | lb1 | db1 | Serveurs web |
| --- | --- | --- | --- |
| staging | 192.168.56.10 | 192.168.56.20 | 2, à partir de 192.168.56.31 |
| production | 192.168.56.60 | 192.168.56.70 | 3, à partir de 192.168.56.81 |

Nous avons choisi des adresses IP fixes. L'inventaire reste valable après un
redémarrage, et les règles de pare-feu sont plus simples à écrire.

Chaque VM a deux cartes réseau. La première (NAT) sert à télécharger les
paquets. La deuxième (réseau privé hôte) sert aux échanges entre les machines.

## 3. Prérequis

Nous travaillons sur deux systèmes différents, et le même code tourne sur
les deux :

| Poste | Poste de contrôle | VirtualBox |
| --- | --- | --- |
| Windows | Ubuntu 22.04 dans WSL (Ansible ne s'installe pas sous Windows) | installé côté Windows |
| Linux | Zorin OS 17 (base Ubuntu 22.04), directement | installé sous Linux |

Le script `terraform/scripts/common.sh` détecte s'il tourne dans WSL et
adapte les chemins de VirtualBox (`C:\...` ou `/home/...`).

| Outil | Version | Vérification |
| --- | --- | --- |
| VirtualBox | 7.x | `VBoxManage --version` (`VBoxManage.exe` sous WSL) |
| Réseau privé hôte | carte en 192.168.56.1 | `VBoxManage list hostonlyifs` |
| Ansible | ansible-core 2.17 | `ansible --version` |
| Terraform | 1.5 ou plus | `terraform version` |
| Paquets Ubuntu | git, curl, genisoimage, python3-venv | `sudo apt install -y git curl genisoimage python3-venv` |
| Clé SSH | `~/.ssh/id_ed25519_orion` | `ssh-keygen -t ed25519 -N '' -f ~/.ssh/id_ed25519_orion` |

**Sous Linux**, deux étapes en plus :
- créer le réseau privé hôte avec `VBoxManage hostonlyif create`, puis
  `VBoxManage hostonlyif ipconfig vboxnet0 --ip 192.168.56.1 --netmask 255.255.255.0` ;
- si Secure Boot est actif, faire signer les modules de VirtualBox par une
  clé MOK enregistrée : `sudo mokutil --import /var/lib/shim-signed/mok/MOK.der`,
  puis « Enroll MOK » au redémarrage, puis `sudo /sbin/vboxconfig`.

**Sous WSL**, le projet doit être cloné dans le dossier Linux (`~`) et non
dans `/mnt/c`, sinon Ansible ignore le fichier `ansible.cfg`.

Terraform s'installe en suivant la [documentation officielle](https://developer.hashicorp.com/terraform/install).
Pour Ansible, nous utilisons un environnement Python, car la version fournie
par `apt` sur Ubuntu 22.04 est trop ancienne :

```bash
python3 -m venv ~/venv-orion
source ~/venv-orion/bin/activate
pip install -r ansible/requirements.txt
```
