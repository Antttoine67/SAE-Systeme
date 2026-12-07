#!/bin/bash
# SAÉ 1.03, groupe S1E : Noé Mertz, Antoine Klein

# ---------- Fonctions outils ----------

# Affiche une fenêtre avec un titre ($1) et un texte ($2)
message() {
    whiptail --title "$1" --msgbox "$2" 0 0
}

# Pose une question et renvoie la réponse tapée
# 3>&1 1>&2 2>&3 : whiptail écrit la réponse sur la sortie d'erreur,
# on échange les sorties pour la récupérer avec $( )
saisie() {
    whiptail --title "$1" --inputbox "$2" 15 60 3>&1 1>&2 2>&3
}

# Question Oui / Non : renvoie 0 si on répond Oui
confirmation() {
    whiptail --title "Confirmation" --yesno "$1" 10 60
}

# Message d'au revoir puis fin du script
do_exit() {
    whiptail --msgbox "Au revoir !" 8 30
    clear
    exit 0
}

# Vérifie qu'un nom a été saisi et que l'utilisateur existe
verifier_utilisateur() {
    if [ -z "$1" ]; then
        message "Erreur" "Aucun nom saisi, opération annulée."
        return 1
    fi
    if ! id "$1" > /dev/null 2>&1; then
        message "Erreur" "L'utilisateur $1 n'existe pas."
        return 1
    fi
}

# Vérifie qu'un nom a été saisi et que le groupe existe dans /etc/group
verifier_groupe() {
    if [ -z "$1" ]; then
        message "Erreur" "Aucun groupe saisi, opération annulée."
        return 1
    fi
    if ! grep -q "^$1:" /etc/group; then
        message "Erreur" "Le groupe $1 n'existe pas."
        return 1
    fi
}

# ---------- Utilisateurs et groupes ----------

# Chaque utilisateur créé avec useradd -m a un dossier dans /home
lister_utilisateurs() {
    liste=$(ls /home)
    message "Utilisateurs" "Utilisateurs du système (dossiers de /home) :

$liste"
}

# Les nouveaux groupes sont ajoutés à la fin de /etc/group
lister_groupes() {
    liste=$(tail -n 15 /etc/group)
    message "Groupes" "Derniers groupes (nom:x:GID:membres) :

$liste"
}

# -m crée le dossier /home/nom, -s choisit le shell
creer_utilisateur() {
    nom=$(saisie "Créer un utilisateur" "Nom du nouvel utilisateur :")
    if [ -z "$nom" ]; then
        message "Erreur" "Aucun nom saisi, opération annulée."
        return
    fi
    if id "$nom" > /dev/null 2>&1; then
        message "Erreur" "L'utilisateur $nom existe déjà."
        return
    fi
    if useradd -m -s /bin/bash "$nom" 2> /dev/null; then
        message "Créer un utilisateur" "L'utilisateur $nom a été créé.
Pensez à lui donner un mot de passe."
    else
        message "Erreur" "Impossible de créer $nom.
Le nom doit commencer par une lettre minuscule, sans espace ni accent."
    fi
}

# Refuse les comptes du système (UID < 1000), -r supprime aussi le dossier
supprimer_utilisateur() {
    nom=$(saisie "Supprimer un utilisateur" "Nom de l'utilisateur à supprimer :")
    verifier_utilisateur "$nom" || return
    if [ "$(id -u "$nom")" -lt 1000 ]; then
        message "Erreur" "$nom est un compte du système, il ne faut pas le supprimer."
        return
    fi
    if confirmation "Voulez-vous vraiment supprimer $nom et son dossier ?"; then
        if userdel -r "$nom" 2> /dev/null; then
            message "Supprimer un utilisateur" "L'utilisateur $nom a été supprimé."
        else
            message "Erreur" "Impossible de supprimer $nom (il est peut-être connecté)."
        fi
    fi
}

# Crée un groupe s'il n'existe pas déjà
creer_groupe() {
    groupe=$(saisie "Créer un groupe" "Nom du nouveau groupe :")
    if [ -z "$groupe" ]; then
        message "Erreur" "Aucun nom saisi, opération annulée."
        return
    fi
    if grep -q "^$groupe:" /etc/group; then
        message "Erreur" "Le groupe $groupe existe déjà."
        return
    fi
    if groupadd "$groupe" 2> /dev/null; then
        message "Créer un groupe" "Le groupe $groupe a été créé."
    else
        message "Erreur" "Impossible de créer le groupe $groupe (nom invalide ?)."
    fi
}

# Supprime un groupe après confirmation
supprimer_groupe() {
    groupe=$(saisie "Supprimer un groupe" "Nom du groupe à supprimer :")
    verifier_groupe "$groupe" || return
    if confirmation "Voulez-vous vraiment supprimer le groupe $groupe ?"; then
        if groupdel "$groupe" 2> /dev/null; then
            message "Supprimer un groupe" "Le groupe $groupe a été supprimé."
        else
            message "Erreur" "Impossible de supprimer $groupe.
C'est peut-être le groupe principal d'un utilisateur."
        fi
    fi
}

# -a ajoute le groupe sans retirer les autres groupes de l'utilisateur
ajouter_groupe() {
    nom=$(saisie "Ajouter à un groupe" "Nom de l'utilisateur :")
    verifier_utilisateur "$nom" || return
    groupe=$(saisie "Ajouter à un groupe" "Nom du groupe :")
    verifier_groupe "$groupe" || return
    usermod -aG "$groupe" "$nom"
    message "Ajouter à un groupe" "$nom fait maintenant partie du groupe $groupe.
$(groups "$nom")"
}

# Retire un utilisateur d'un groupe
retirer_groupe() {
    nom=$(saisie "Retirer d'un groupe" "Nom de l'utilisateur :")
    verifier_utilisateur "$nom" || return
    groupe=$(saisie "Retirer d'un groupe" "Nom du groupe :")
    verifier_groupe "$groupe" || return
    if gpasswd -d "$nom" "$groupe" > /dev/null 2>&1; then
        message "Retirer d'un groupe" "$nom a été retiré du groupe $groupe."
    else
        message "Erreur" "$nom ne fait pas partie du groupe $groupe."
    fi
}

# passwd demande le mot de passe deux fois et vérifie qu'ils sont identiques
changer_motdepasse() {
    nom=$(saisie "Changer un mot de passe" "Nom de l'utilisateur :")
    verifier_utilisateur "$nom" || return
    clear
    if passwd "$nom"; then
        message "Changer un mot de passe" "Le mot de passe de $nom a été changé."
    else
        message "Erreur" "Le mot de passe de $nom n'a pas été changé."
    fi
}

# Menu en boucle : Retour ou Annuler ramène au menu principal
menu_utilisateurs() {
    while true; do
        CHOIX=$(whiptail --title "Utilisateurs et groupes" --menu "Choisissez une option :" 18 60 10 \
            "1" "Lister les utilisateurs" \
            "2" "Lister les groupes" \
            "3" "Créer un utilisateur" \
            "4" "Supprimer un utilisateur" \
            "5" "Créer un groupe" \
            "6" "Supprimer un groupe" \
            "7" "Ajouter un utilisateur à un groupe" \
            "8" "Retirer un utilisateur d'un groupe" \
            "9" "Changer un mot de passe" \
            "10" "Retour" 3>&1 1>&2 2>&3)
        case $CHOIX in
            1) lister_utilisateurs ;;
            2) lister_groupes ;;
            3) creer_utilisateur ;;
            4) supprimer_utilisateur ;;
            5) creer_groupe ;;
            6) supprimer_groupe ;;
            7) ajouter_groupe ;;
            8) retirer_groupe ;;
            9) changer_motdepasse ;;
            *) return ;;
        esac
    done
}

# ---------- Système de fichiers ----------

# Garde seulement les vraies partitions (lignes qui commencent par /dev)
espace_disque() {
    infos=$(df -h | grep "^/dev")
    message "Espace disque" "Partition, taille, utilisé, libre, % utilisé :

$infos"
}

# Cherche un fichier par son nom, 15 résultats au maximum
rechercher_fichier() {
    fichier=$(saisie "Rechercher un fichier" "Nom du fichier à chercher :")
    if [ -z "$fichier" ]; then
        message "Erreur" "Aucun nom saisi, opération annulée."
        return
    fi
    dossier=$(saisie "Rechercher un fichier" "Dans quel dossier chercher ? (exemple : /home)")
    if [ ! -d "$dossier" ]; then
        message "Erreur" "Le dossier $dossier n'existe pas."
        return
    fi
    resultat=$(find "$dossier" -name "$fichier" 2> /dev/null | head -15)
    if [ -z "$resultat" ]; then
        message "Rechercher un fichier" "Aucun fichier $fichier trouvé dans $dossier."
    else
        message "Rechercher un fichier" "Fichiers trouvés (15 au maximum) :

$resultat"
    fi
}

# -s : un seul total, -h : taille lisible (Ko, Mo, Go)
taille_repertoire() {
    dossier=$(saisie "Taille d'un répertoire" "Chemin du répertoire (exemple : /home) :")
    if [ ! -d "$dossier" ]; then
        message "Erreur" "Le répertoire $dossier n'existe pas."
        return
    fi
    taille=$(du -sh "$dossier" 2> /dev/null)
    message "Taille d'un répertoire" "Taille et chemin :

$taille"
}

# Menu du système de fichiers
menu_fichiers() {
    while true; do
        CHOIX=$(whiptail --title "Système de fichiers" --menu "Choisissez une option :" 12 60 4 \
            "1" "Voir l'espace disque disponible" \
            "2" "Rechercher un fichier" \
            "3" "Taille d'un répertoire" \
            "4" "Retour" 3>&1 1>&2 2>&3)
        case $CHOIX in
            1) espace_disque ;;
            2) rechercher_fichier ;;
            3) taille_repertoire ;;
            *) return ;;
        esac
    done
}

# ---------- Mémoire et processus ----------

# Mémoire totale, utilisée, libre et disponible
memoire_disponible() {
    message "Mémoire" "$(free -h)"
}

# --no-headers : on ne compte pas la ligne de titre
nombre_processus() {
    nombre=$(ps -e --no-headers | wc -l)
    message "Processus" "Il y a $nombre processus en cours."
}

# Compte les services que systemd a démarrés
services_actifs() {
    nombre=$(systemctl list-units --type=service --state=active --no-legend | wc -l)
    message "Services" "Il y a $nombre services actifs."
}

# Les 20 premières lignes de la liste des processus
liste_processus() {
    liste=$(ps -e | head -20)
    message "Liste des processus" "$liste"
}

# Lance ou arrête un service puis affiche son nouvel état
gerer_service() {
    service=$(saisie "Lancer / arrêter un service" "Nom du service (exemple : cron) :")
    if [ -z "$service" ]; then
        message "Erreur" "Aucun nom saisi, opération annulée."
        return
    fi
    if ! systemctl list-unit-files --type=service | grep -q "^$service.service"; then
        message "Erreur" "Le service $service n'existe pas."
        return
    fi
    etat=$(systemctl is-active "$service")
    ACTION=$(whiptail --title "Service $service" --menu "Le service est : $etat" 12 50 2 \
        "1" "Lancer le service" \
        "2" "Arrêter le service" 3>&1 1>&2 2>&3)
    case $ACTION in
        1) systemctl start "$service" ;;
        2) systemctl stop "$service" ;;
        *) return ;;
    esac
    message "Service $service" "Le service est maintenant : $(systemctl is-active "$service")"
}

# Menu mémoire et processus
menu_processus() {
    while true; do
        CHOIX=$(whiptail --title "Mémoire et processus" --menu "Choisissez une option :" 14 60 6 \
            "1" "Voir la mémoire disponible" \
            "2" "Compter les processus" \
            "3" "Lister les processus" \
            "4" "Compter les services actifs" \
            "5" "Lancer / arrêter un service" \
            "6" "Retour" 3>&1 1>&2 2>&3)
        case $CHOIX in
            1) memoire_disponible ;;
            2) nombre_processus ;;
            3) liste_processus ;;
            4) services_actifs ;;
            5) gerer_service ;;
            *) return ;;
        esac
    done
}

# ---------- Réseau ----------

# -br : une ligne par interface avec son état et ses adresses IP
interfaces_reseau() {
    message "Interfaces réseau" "Interface, état, adresses IP :

$(ip -br a)"
}

# Demande une interface et vérifie qu'elle existe dans /sys/class/net
choisir_interface() {
    interface=$(saisie "Réseau" "Interfaces disponibles :
$(ls /sys/class/net)

Nom de l'interface :")
    if [ -z "$interface" ] || [ ! -d "/sys/class/net/$interface" ]; then
        message "Erreur" "L'interface $interface n'existe pas."
        return 1
    fi
}

# Différence des compteurs du noyau sur 1 seconde = octets par seconde
trafic_reseau() {
    choisir_interface || return
    rx1=$(cat /sys/class/net/$interface/statistics/rx_bytes)
    tx1=$(cat /sys/class/net/$interface/statistics/tx_bytes)
    sleep 1
    rx2=$(cat /sys/class/net/$interface/statistics/rx_bytes)
    tx2=$(cat /sys/class/net/$interface/statistics/tx_bytes)
    message "Trafic réseau" "Interface $interface :

Entrée : $((rx2 - rx1)) octets par seconde
Sortie : $((tx2 - tx1)) octets par seconde"
}

# Les interfaces virtuelles (comme lo) n'ont pas de vitesse
vitesse_reseau() {
    choisir_interface || return
    vitesse=$(cat /sys/class/net/$interface/speed 2> /dev/null)
    if [ -z "$vitesse" ] || [ "$vitesse" -lt 0 ]; then
        message "Vitesse réseau" "La vitesse de $interface n'est pas connue (interface virtuelle)."
    else
        message "Vitesse réseau" "La vitesse de $interface est de $vitesse Mb/s."
    fi
}

# -c 3 : envoie 3 paquets puis s'arrête
tester_connexion() {
    adresse=$(saisie "Tester la connexion" "Adresse IP ou nom de la machine (exemple : 8.8.8.8) :")
    if [ -z "$adresse" ]; then
        message "Erreur" "Aucune adresse saisie, opération annulée."
        return
    fi
    if ping -c 3 "$adresse" > /dev/null 2>&1; then
        message "Tester la connexion" "La machine $adresse répond."
    else
        message "Tester la connexion" "La machine $adresse ne répond pas."
    fi
}

# Menu réseau
menu_reseau() {
    while true; do
        CHOIX=$(whiptail --title "Réseau" --menu "Choisissez une option :" 13 60 5 \
            "1" "Voir les interfaces et les adresses IP" \
            "2" "Voir le trafic réseau" \
            "3" "Voir la vitesse de la carte réseau" \
            "4" "Tester la connexion (ping)" \
            "5" "Retour" 3>&1 1>&2 2>&3)
        case $CHOIX in
            1) interfaces_reseau ;;
            2) trafic_reseau ;;
            3) vitesse_reseau ;;
            4) tester_connexion ;;
            *) return ;;
        esac
    done
}

# ---------- Informations sur la machine ----------

infos_systeme() {
    message "Informations sur la machine" "Nom de la machine : $(hostname)
Version du noyau : $(uname -r)
Allumée depuis : $(uptime -p)
Date : $(date)
Utilisateurs connectés : $(who | wc -l)"
}

# ---------- Programme principal ----------

# Le script doit être lancé en root (UID 0) avec sudo
if [ "$(id -u)" -ne 0 ]; then
    echo "Ce script doit être lancé en administrateur : sudo $0"
    exit 1
fi

# Menu principal en boucle, Quitter ou Annuler appelle do_exit
while true; do
    CHOIX=$(whiptail --title "Menu principal" --menu "Choisissez une catégorie :" 14 50 6 \
        "1" "Utilisateurs et groupes" \
        "2" "Système de fichiers" \
        "3" "Mémoire et processus" \
        "4" "Réseau" \
        "5" "Informations sur la machine" \
        "6" "Quitter" 3>&1 1>&2 2>&3)
    case $CHOIX in
        1) menu_utilisateurs ;;
        2) menu_fichiers ;;
        3) menu_processus ;;
        4) menu_reseau ;;
        5) infos_systeme ;;
        *) do_exit ;;
    esac
done
