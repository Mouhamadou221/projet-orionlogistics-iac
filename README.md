# OrionLogistics : infrastructure as code

Projet de fin de module Ansible et Terraform, réalisé en binôme par
Mouhamadou N'DIAYE et Lucas TILLOU.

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

## 4. Choix du provider Terraform

Avant de choisir, nous avons comparé trois solutions :

| Solution | Avantage | Pourquoi nous ne l'avons pas retenue |
| --- | --- | --- |
| `terra-farm/virtualbox` | Provider dédié à VirtualBox | Il est annoncé comme expérimental et cherche des mainteneurs |
| `dmacvicar/libvirt` | Provider complet pour KVM | KVM n'existe pas sous Windows, or l'un de nous travaille sous Windows |
| `bpg/proxmox` | Provider complet | Nous n'avons pas de serveur Proxmox |

VirtualBox est le seul hyperviseur disponible sur nos deux postes. Nous avons
utilisé deux éléments officiels :
- la ressource `terraform_data`, intégrée à Terraform, qui lance un script
  appelant `VBoxManage`, la commande officielle de VirtualBox ;
- le provider `hashicorp/local`, qui génère l'inventaire Ansible.

Ce choix nous permet de fixer les adresses IP et d'injecter la clé SSH avec
cloud-init. Les commandes `plan`, `apply` et `destroy` fonctionnent
normalement, sous WSL comme sous Linux.

**Limite de ce choix :** Terraform connaît les VM qu'il a créées, mais il ne
détecte pas une VM modifiée ou supprimée à la main dans VirtualBox. Dans ce
cas, il faut demander sa recréation :

```bash
terraform apply -var-file="staging.tfvars" -replace='terraform_data.vm["web1"]'
```

## 5. Adaptations

- **Nombre de machines : aucune réduction.** Nous respectons les quantités du
  sujet, 4 VM en staging et 5 en production. Avec moins de mémoire, on peut
  allumer un seul environnement à la fois, car chacun a son fichier
  `.tfvars`, son workspace Terraform et son inventaire.
- **Deux systèmes différents.** Le même code tourne sous Windows (WSL) et
  sous Linux. Le script `common.sh` choisit le chemin des VM :
  `/mnt/c/orion-vms` sous WSL, `~/orion-vms` sous Linux. On peut le changer
  avec la variable d'environnement `ORION_VM_ROOT`.

## 6. Créer les machines virtuelles

Cloner le projet :

```bash
git clone https://github.com/Mouhamadou221/projet-orionlogistics-iac.git
cd projet-orionlogistics-iac
```

Préparer l'image de base Ubuntu 22.04, une seule fois. Le script télécharge
l'image officielle et vérifie son empreinte SHA-256 :

```bash
bash terraform/scripts/prepare_image.sh
```

Créer les VM de staging :

```bash
cd terraform
terraform init
terraform workspace select -or-create staging
terraform plan -var-file="staging.tfvars"
terraform apply -var-file="staging.tfvars"
```

Nous utilisons un workspace par environnement pour séparer les fichiers
d'état. Sans cela, déployer la production remplacerait staging. Une condition
dans `main.tf` bloque la commande si le workspace ne correspond pas au
fichier `.tfvars`.

![Résultat de terraform apply](docs/01-terraform-apply.png)

Vérifier l'inventaire généré et la connexion aux machines :

```bash
cd ../ansible
cat inventories/staging/hosts.ini
ansible all -i inventories/staging/hosts.ini -m ping --ask-vault-pass
```

Éteindre ou rallumer les VM sans les détruire, depuis la racine du projet :

```bash
bash terraform/scripts/power.sh staging stop
bash terraform/scripts/power.sh staging start
```

## 7. Configurer les secrets

Tous les mots de passe sont dans un fichier `vault.yml` chiffré avec Ansible
Vault. Il y en a un par environnement, avec des mots de passe différents.

Nous avons suivi la convention du sujet : `db_password`, lisible dans
`group_vars/all/main.yml`, renvoie vers `vault_db_password`, chiffrée dans
`group_vars/all/vault.yml`. On voit ainsi quelles variables existent sans
avoir à déchiffrer le fichier.

Le mot de passe du Vault n'est pas dans le dépôt, il est transmis séparément.
Sans lui, il faut recréer le fichier en suivant le modèle
`docs/vault.example.yml` :

```bash
cd ansible
rm inventories/staging/group_vars/all/vault.yml
ansible-vault create inventories/staging/group_vars/all/vault.yml
```

## 8. Les rôles Ansible

Nous avons créé un rôle par service. Chaque rôle peut ainsi être relu, testé
et relancé séparément. Tous suivent la structure standard (`tasks`,
`handlers`, `templates`, `defaults`, `meta`).

| Rôle | Groupe | Ce qu'il fait | Variables principales |
| --- | --- | --- | --- |
| common | tous | Mise à jour, fuseau horaire, utilisateur d'administration, pare-feu UFW, durcissement SSH | `common_timezone`, `common_admin_user` |
| mariadb | db | Installation, écoute sur l'adresse interne, base, utilisateur limité aux serveurs web, import des colis | `mariadb_bind_address`, `db_name`, `db_user` |
| php | web | Installation de PHP-FPM 8.1 et de `php-mysql`, réglages PHP | `php_version`, `php_packages`, `php_memory_limit` |
| nginx | web | Installation, virtual host, suppression du site par défaut, port 80 ouvert à lb1 seulement | `nginx_port`, `nginx_document_root` |
| app | web | Fichiers PHP et `config.php` avec les identifiants de la base | `app_root`, `app_environment`, `app_db_host` |
| haproxy | lb | Répartition de charge vers tout le groupe web, contrôle de santé, page de statistiques protégée | `haproxy_stats_port`, `haproxy_stats_user`, `haproxy_web_port` |

Quelques choix que nous voulons expliquer :
- **common** autorise SSH avant d'activer le pare-feu. Dans l'autre sens,
  Ansible perdrait la connexion.
- **common** et **haproxy** utilisent `validate` : les fichiers sudo, SSH et
  HAProxy sont testés avant d'être installés.
- **mariadb** importe un fichier SQL que l'on peut relancer sans danger,
  grâce à `IF NOT EXISTS` et `INSERT IGNORE`.
- **app** place `config.php` en dehors du dossier public, pour que Nginx ne
  puisse pas l'envoyer à un visiteur.
- **haproxy** construit sa liste de serveurs avec une boucle sur le groupe
  `web` de l'inventaire. Aucune adresse n'est écrite à la main.

Chaque rôle ouvre uniquement le port dont il a besoin :

| Serveur | Port | Autorisé depuis |
| --- | --- | --- |
| tous | 22 | partout, avec une clé SSH uniquement |
| lb1 | 80 | partout |
| lb1 | 8404 (statistiques) | partout, avec un mot de passe |
| web | 80 | lb1 uniquement |
| db1 | 3306 | serveurs web uniquement |

![Page servie par web1](docs/03-page-web1.png)
![Page servie par web2](docs/04-page-web2.png)
![Statistiques HAProxy](docs/05-haproxy-stats.png)

## 9. Bonnes pratiques Ansible appliquées

Nous nous sommes appuyés sur la page de conseils de la documentation
officielle, citée dans le sujet.

| Bonne pratique | Ce que nous avons fait |
| --- | --- |
| Rester simple | Un rôle par service, pas de fonction avancée inutile |
| Versionner le projet | Un commit par étape, avec un message qui explique le changement |
| Nommer les plays et les tâches | Chaque tâche a un nom qui décrit son but |
| Écrire `state` explicitement | `present`, `started` ou `absent` est indiqué quand le module le permet |
| Utiliser les noms complets des modules | `ansible.builtin.apt`, `community.general.ufw`, etc. |
| Commenter ce qui n'est pas évident | Commentaires dans les variables, les templates et les scripts |
| Grouper les machines par fonction | Groupes `lb`, `web` et `db` |
| Séparer staging et production | Un inventaire et des variables par environnement |
| Garder visibles les variables chiffrées | Préfixe `vault_` et renvoi depuis un fichier lisible |
| Tester en staging d'abord | `--syntax-check`, `ansible-lint`, puis staging avant production |

Nous avons aussi respecté les exigences du sujet :
- **Ni `shell` ni `command`.** Nous utilisons uniquement des modules Ansible.
- **Handlers.** Un service redémarre seulement si sa configuration a changé.
- **Valeurs par défaut** dans `defaults/main.yml`. Les valeurs propres à un
  environnement sont dans `group_vars/`, jamais en dur dans un rôle.
- **`validate`** sur les fichiers sensibles (sudo, SSH, HAProxy) : Ansible
  teste le fichier avant de l'installer.
- **`no_log`** sur les tâches qui manipulent un mot de passe.

`ansible-lint` passe sans erreur ni avertissement avec le profil
`production`, le plus strict :

![Résultat d'ansible-lint](docs/06-ansible-lint.png)

## 10. Déployer et vérifier

Depuis le dossier `ansible` :

```bash
ansible-playbook -i inventories/staging/hosts.ini site.yml --ask-vault-pass
```

L'ordre est celui du sujet : `common` partout, puis la base, puis les
serveurs web, puis le répartiteur. La base passe avant les serveurs web, car
l'application en a besoin pour fonctionner.

Le playbook se termine par `verify.yml`, qui contrôle avec `uri` et `assert`
que :
- le répartiteur répond avec le code 200 ;
- chaque serveur web répond ;
- la page affiche bien les colis de la base.

Ouvrir ensuite http://192.168.56.10 et rafraîchir : le nom du serveur web
change. Les statistiques HAProxy sont sur http://192.168.56.10:8404/stats
(utilisateur `admin`).

Les tags permettent de lancer une seule partie (`common`, `mariadb`, `php`,
`nginx`, `app`, `haproxy`, `db`, `web`, `lb`, `verify`) :

```bash
ansible-playbook -i inventories/staging/hosts.ini site.yml --ask-vault-pass --tags nginx
```

Contrôler le code :

```bash
ansible-playbook -i inventories/staging/hosts.ini site.yml --syntax-check
ansible-lint
```

**Idempotence.** Nous avons lancé le playbook deux fois de suite. La deuxième
fois, `changed=0` sur toutes les machines : Ansible ne modifie que ce qui
n'est pas conforme.

![Second PLAY RECAP](docs/02-play-recap-changed-0.png)

## 11. Ajouter un serveur, changer d'environnement, détruire

**Ajouter un serveur web.** Nous modifions uniquement `web_count` dans
`terraform/staging.tfvars`, puis nous relançons les deux outils :

```bash
cd terraform
terraform apply -var-file="staging.tfvars"
cd ../ansible
ansible-playbook -i inventories/staging/hosts.ini site.yml --ask-vault-pass
```

Terraform crée web3 et l'ajoute à l'inventaire. Ansible l'installe,
l'autorise sur la base, l'ajoute à HAProxy et le teste dans `verify.yml`.
Aucun autre fichier n'est modifié.

![Ajout de web3](docs/07-ajout-web3.png)

**Retirer un serveur.** En repassant `web_count` à 2, Terraform supprime web3
et HAProxy le retire de sa liste, car son template est régénéré à chaque
passage. En revanche, l'utilisateur de la base et la règle de pare-feu de
web3 restent sur db1 : le rôle `mariadb` ajoute des accès mais n'en retire
pas (voir les limites).

**Déployer la production.** Le code est le même, seuls le fichier `.tfvars`
et l'inventaire changent. Les deux environnements peuvent tourner en même
temps, car chacun a son propre workspace Terraform et ses propres adresses :

```bash
cd terraform
terraform workspace select -or-create production
terraform apply -var-file="production.tfvars"
cd ../ansible
ansible-playbook -i inventories/production/hosts.ini site.yml --ask-vault-pass
```

![Environnement de production](docs/08-production.png)

**Détruire un environnement :**

```bash
cd terraform
terraform workspace select staging
terraform destroy -var-file="staging.tfvars"
```

`destroy` supprime aussi le fichier `hosts.ini` de l'environnement, car c'est
Terraform qui le génère. Le prochain `apply` le recrée.

## 12. Bonus réalisés

Nous avons choisi des bonus simples et utiles au quotidien.

**Script de déploiement.** `deploy.sh` vérifie le nom de l'environnement,
choisit le bon workspace Terraform, puis enchaîne `terraform apply` et
`ansible-playbook`. Terraform demande toujours une confirmation avant d'agir :

```bash
./deploy.sh staging
```

**Sauvegarde quotidienne.** Le rôle `backup` planifie un `mysqldump` chaque
nuit à 2 h 30 sur db1, dans `/var/backups/orion`, et garde 7 jours. Le mot de
passe n'est pas écrit dans le script : il est lu dans `/root/.my.cnf`, réservé
à root. Variables : `backup_hour`, `backup_minute`, `backup_retention_days`.

Pour restaurer une sauvegarde, sur db1 :

```bash
sudo sh -c 'zcat /var/backups/orion/NOM_DU_FICHIER.sql.gz | mariadb orion_staging'
```

**Test de panne.** Nous avons arrêté Nginx sur web1. Après quelques secondes,
HAProxy l'a retiré grâce au contrôle de santé `/health.php`, et web2 a
continué à répondre : le site n'a pas été coupé. En relançant le playbook avec
`--tags web`, Ansible a redémarré Nginx, seule tâche en `changed`.

## 13. Difficultés rencontrées et solutions

| Difficulté | Notre solution |
| --- | --- |
| Ansible ne s'installe pas sous Windows | Le poste Windows utilise WSL comme poste de contrôle, et Terraform pilote VirtualBox avec `VBoxManage.exe` |
| Le même code devait tourner sous WSL et sous Linux, avec des chemins différents (`C:\...` et `/home/...`) | `common.sh` détecte WSL avec `/proc/version` et traduit les chemins avec `host_join` et `host_path` |
| Sous Linux, VirtualBox ne démarrait pas : avec Secure Boot, le noyau refusait ses modules non signés | La clé MOK a été enregistrée dans le firmware (`mokutil --import`, puis « Enroll MOK » au redémarrage). `vboxconfig` signe maintenant les modules automatiquement |
| Sous Linux, le réseau privé hôte n'existe pas par défaut | Création de `vboxnet0` en 192.168.56.1 avec `VBoxManage hostonlyif`, documentée dans les prérequis |
| Ansible affichait un avertissement, car un hôte et un groupe avaient le même nom | Les machines s'appellent `lb1` et `db1`, et les groupes `lb` et `db` |
| L'import SQL échouait au deuxième lancement, car la table existait déjà | Le fichier SQL utilise `IF NOT EXISTS` et `INSERT IGNORE`, il peut être relancé sans danger |
| Les VM restaient bloquées à la création : le service VBoxSVC, démarré sous le verrou `flock`, en héritait et ne le relâchait jamais | `flock -o` garde le verrou dans `flock` sans le transmettre aux processus enfants |
| Après la réparation d'un serveur, HAProxy ne le remettait pas tout de suite en service | C'est le comportement voulu : HAProxy attend plusieurs contrôles de santé réussis avant de renvoyer du trafic |

## 14. Limites et améliorations possibles

- lb1 et db1 sont uniques : si l'un des deux tombe, le site est coupé. On
  pourrait doubler le répartiteur avec keepalived et répliquer la base.
- Quand on retire un serveur web, son utilisateur de base et sa règle de
  pare-feu restent sur db1. Le rôle ajoute des accès, mais n'en supprime pas.
- Terraform ne détecte pas une VM supprimée à la main dans VirtualBox. Il faut
  alors la recréer avec `-replace`.
- Le site est en HTTP. En production réelle, il faudrait du HTTPS.
- Les serveurs web sont mis à jour en même temps. L'option `serial` d'Ansible
  permettrait de les traiter un par un, sans interruption.
- Les sauvegardes restent sur db1. Il faudrait aussi les copier sur une autre
  machine.

## 15. Preuves de fonctionnement

| Preuve | Fichier |
| --- | --- |
| Résultat de `terraform apply` | `docs/01-terraform-apply.png` |
| Second PLAY RECAP avec `changed=0` | `docs/02-play-recap-changed-0.png` |
| Page servie par web1, puis par web2 | `docs/03-page-web1.png`, `docs/04-page-web2.png` |
| Statistiques HAProxy | `docs/05-haproxy-stats.png` |
| Résultat d'`ansible-lint` | `docs/06-ansible-lint.png` |
| Ajout de web3 | `docs/07-ajout-web3.png` |
| Environnement de production | `docs/08-production.png` |

## 16. Sources

- Documentation d'Ansible : https://docs.ansible.com
- Bonnes pratiques Ansible : https://docs.ansible.com/ansible/latest/tips_tricks/ansible_tips_tricks.html
- Ansible Vault : https://docs.ansible.com/ansible/latest/vault_guide/index.html
- Documentation de Terraform : https://developer.hashicorp.com/terraform/docs
- Provider terra-farm/virtualbox (étudié, non retenu) : https://github.com/terra-farm/terraform-provider-virtualbox
- Provider dmacvicar/libvirt (étudié, non retenu) : https://github.com/dmacvicar/terraform-provider-libvirt
- Documentation de HAProxy : https://docs.haproxy.org
- Documentation de cloud-init (source NoCloud) : https://cloudinit.readthedocs.io
- Manuel de VirtualBox (`VBoxManage`) : https://www.virtualbox.org/manual/
- Images cloud Ubuntu : https://cloud-images.ubuntu.com
- Assistant IA (Claude) : aide à l'écriture du code et de la documentation,
  et au diagnostic des erreurs. Nous avons relu, testé et adapté l'ensemble.

Nous n'avons utilisé aucun rôle externe d'Ansible Galaxy.
