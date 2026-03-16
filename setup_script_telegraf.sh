#!/bin/bash

# Automated SOC Components Setup Script
# Author: Ghazi Mabrouki

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[0;33m'
NC='\033[0m'
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

command_exists() {
  command -v "$1" >/dev/null 2>&1
}

run_local_script() {
  local script_name="$1"
  shift || true
  local script_path="${SCRIPT_DIR}/${script_name}"

  if [[ ! -f "$script_path" ]]; then
    echo -e "${RED}Error: Missing script ${script_name} in ${SCRIPT_DIR}.${NC}"
    exit 1
  fi

  chmod +x "$script_path"
  "$script_path" "$@"
}

check_root_privileges() {
  if [[ $(id -u) -ne 0 ]]; then
    echo -e "${RED}Error: This script must be run with root privileges.${NC}"
    exit 1
  fi
}

check_prerequisites() {
  local prerequisites=("git" "curl" "figlet" "lolcat")
  local missing_prerequisites=()

  for prerequisite in "${prerequisites[@]}"; do
    if ! command_exists "$prerequisite"; then
      missing_prerequisites+=("$prerequisite")
    fi
  done

  if [ ${#missing_prerequisites[@]} -eq 0 ]; then
    echo -e "${GREEN}All prerequisites are installed.${NC}"
  else
    echo -e "${RED}Prerequisites missing:${NC}"
    for prerequisite in "${missing_prerequisites[@]}"; do
      echo -e "  - $prerequisite"
    done
    echo -e "Installing missing prerequisites..."
    install_prerequisites
  fi
}

install_prerequisites() {
  local prerequisites=("lsb-release" "curl" "apt-transport-https" "zip" "unzip" "gnupg" "lolcat" "figlet")

  echo -e "${GREEN}Installing prerequisites...${NC}"
  apt-get update
  apt-get install -y "${prerequisites[@]}"
  echo -e "${GREEN}All prerequisites have been installed.${NC}"
}

check_and_install_lolcat() {
  if ! command_exists "lolcat"; then
    echo -e "${RED}lolcat is not installed. Installing lolcat...${NC}"
    if command_exists "sudo"; then
      sudo gem install lolcat
      echo -e "${GREEN}lolcat has been installed.${NC}"
    else
      echo -e "${RED}sudo is not available. Please install lolcat manually.${NC}"
    fi
  fi
}

check_and_install_docker() {
  if ! command_exists "docker"; then
    echo -e "${YELLOW}Docker is not installed. Installing Docker...${NC}"
    curl -fsSL https://get.docker.com -o get-docker.sh
    sh get-docker.sh
    systemctl enable docker
    systemctl start docker
    echo -e "${GREEN}Docker has been installed.${NC}"
    rm -f get-docker.sh
  else
    echo -e "${GREEN}Docker is already installed.${NC}"
  fi

  if ! command_exists "docker-compose"; then
    echo -e "${YELLOW}Docker Compose is not installed. Installing Docker Compose...${NC}"
    curl -L "https://github.com/docker/compose/releases/download/v2.24.0/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
    chmod +x /usr/local/bin/docker-compose
    echo -e "${GREEN}Docker Compose has been installed.${NC}"
  else
    echo -e "${GREEN}Docker Compose is already installed.${NC}"
  fi
}

welcome_message() {
  figlet "SOC Setup" | lolcat
  echo -e "${GREEN}Automated SOC Components Setup Script${NC}"
  echo -e "${GREEN}Author: Ghazi Mabrouki${NC}"
  echo ""
  echo -e "${GREEN}This script will help you set up a comprehensive security monitoring environment.${NC}"
  echo "It includes the following components:"
  echo "1. SIEM (Elasticsearch, Kibana, Filebeat)"
  echo "2. NIDS (Suricata)"
  echo "3. HIDS (Wazuh Manager)"
  echo "4. Runtime Security (Falco)"
  echo "5. Host Metrics (Telegraf)"
  echo ""
  echo "The SIEM will be installed with Elasticsearch version 7.17.13 and Wazuh version 4.5, as they were compatible during the script creation."
  echo "Falco will run as a Docker container and send data to Elasticsearch."
  echo "Telegraf will run as a host service, ship host metrics to Elasticsearch, and generate the target-machine bootstrap to monitor remote systems."
  echo "OpenTelemetry, Prometheus, and Machine Metrics/Metricbeat are removed from this setup flow."
}

install_siem() {
  check_and_install_lolcat
  figlet "Starting SIEM Setup" | lolcat
  run_local_script "siem_setup.sh"
  figlet "SIEM Setup Completed" | lolcat
  read -p "Press Enter to continue..."
}

install_suricata() {
  check_and_install_lolcat
  figlet "Starting Suricata Setup" | lolcat
  run_local_script "suricata_setup.sh"
  figlet "Suricata Setup Completed" | lolcat
  read -p "Press Enter to continue..."
}

install_wazuh() {
  check_and_install_lolcat
  figlet "Starting Wazuh Setup" | lolcat
  run_local_script "wazuh_setup.sh"
  figlet "Wazuh Setup Completed" | lolcat
  read -p "Press Enter to continue..."
}

install_falco() {
  check_and_install_lolcat
  check_and_install_docker
  figlet "Starting Falco Setup" | lolcat
  run_local_script "falco_setup.sh"
  figlet "Falco Setup Completed" | lolcat
  read -p "Press Enter to continue..."
}

install_telegraf() {
  check_and_install_lolcat
  figlet "Starting Telegraf Setup" | lolcat

  if [[ ! -f /etc/filebeat/filebeat.yml ]]; then
    echo -e "${YELLOW}Skipping Telegraf: /etc/filebeat/filebeat.yml not found.${NC}"
    echo -e "${YELLOW}Tip: Install SIEM/Filebeat first, then rerun Telegraf setup.${NC}"
    read -p "Press Enter to continue..."
    return 0
  fi

  run_local_script "telegraf_setup.sh"
  figlet "Telegraf Setup Completed" | lolcat
  read -p "Press Enter to continue..."
}

check_system_requirements() {
  total_ram=$(free -m | awk '/^Mem:/{print $2}')
  available_disk_space=$(df -h / | awk 'NR==2{print "Available Disk Space: " $4}')

  echo "Checking Requirements" | lolcat
  echo "Total RAM: ${total_ram} MB" | lolcat
  echo "${available_disk_space}" | lolcat

  if [ "$total_ram" -lt 4096 ]; then
    echo "Warning: Not Enough RAM." | lolcat
    echo -e "${YELLOW}Recommended: 8GB RAM for all components${NC}"
    read -p "Do you want to continue with the installation? (y/n): " continue_choice
    if [ "$continue_choice" != "y" ]; then
      figlet "Setup Aborted" | lolcat
      exit 1
    fi
  fi
}

show_target_telegraf_bootstrap() {
  local bootstrap_path="/root/telegraf-target-bootstrap.sh"
  if [[ -f "$bootstrap_path" ]]; then
    echo ""
    echo -e "${YELLOW}Inject this on the target machine to monitor it with Telegraf:${NC}"
    echo "================================================================"
    cat "$bootstrap_path"
    echo "================================================================"
    echo -e "${GREEN}Saved locally at: ${bootstrap_path}${NC}"
  fi
}

main() {
  check_root_privileges
  check_prerequisites
  check_and_install_lolcat
  welcome_message
  check_system_requirements

  read -p "Do you want to proceed with the setup? (y/n): " choice

  if [ "$choice" != "y" ]; then
    figlet "Setup Aborted" | lolcat
    exit 1
  fi

  read -p "Do you want to install the SIEM (Elasticsearch, Kibana, Filebeat)? (y/n): " install_siem_choice
  if [ "$install_siem_choice" == "y" ]; then
    install_siem
  fi

  read -p "Do you want to install Suricata (NIDS)? (y/n): " install_suricata_choice
  if [ "$install_suricata_choice" == "y" ]; then
    install_suricata
  fi

  read -p "Do you want to install Wazuh (HIDS)? (y/n): " install_wazuh_choice
  if [ "$install_wazuh_choice" == "y" ]; then
    install_wazuh
  fi

  read -p "Do you want to install Falco (Runtime Security)? (y/n): " install_falco_choice
  if [ "$install_falco_choice" == "y" ]; then
    install_falco
  fi

  read -p "Do you want to install Telegraf (Host Metrics)? (y/n): " install_telegraf_choice
  if [ "$install_telegraf_choice" == "y" ]; then
    install_telegraf
  fi

  figlet "All done!" | lolcat
  echo -e "${GREEN}============================================${NC}"
  echo -e "${GREEN}SOC Setup Complete!${NC}"
  echo -e "${GREEN}Author: Ghazi Mabrouki${NC}"
  echo -e "${GREEN}============================================${NC}"
  echo ""
  echo -e "${YELLOW}Access your dashboards at:${NC}"
  echo -e "Kibana: https://$(hostname -I | cut -d' ' -f1):5601"
  echo ""
  echo -e "${YELLOW}System Resources Metrics dashboard import:${NC}"
  echo "If Telegraf was installed and the NDJSON file is present next to this script, Kibana loads it automatically and opens it by default."
  echo ""
  echo -e "${YELLOW}Check service status:${NC}"
  echo "systemctl status elasticsearch kibana filebeat"
  [ "$install_suricata_choice" == "y" ] && echo "systemctl status suricata"
  [ "$install_wazuh_choice" == "y" ] && echo "systemctl status wazuh-manager"
  [ "$install_falco_choice" == "y" ] && echo "docker ps | grep falco"
  [ "$install_telegraf_choice" == "y" ] && echo "systemctl status telegraf"

  [ "$install_telegraf_choice" == "y" ] && show_target_telegraf_bootstrap
}

main



