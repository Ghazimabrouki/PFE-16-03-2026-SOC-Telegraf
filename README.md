# SOC Platform Folder — Updated Telegraf Working Version

**Author & Maintainer:** Ghazi Mabrouki

This folder keeps your existing working SOC scripts and makes the **Telegraf path** the supported metrics path.

## What was updated

- Kept the existing working files in the folder.
- Kept the working Telegraf installer flow:
  - `setup_script_telegraf.sh` → main launcher
  - `telegraf_setup.sh` → Telegraf install, configuration, verification, and target bootstrap generation
- Added automatic Kibana dashboard loading for:
  - `System Resources Metrics.ndjson`
- Added automatic Kibana landing-page configuration so **System Resources Metrics** opens by default after Telegraf setup completes.
- Improved script execution reliability by making `setup_script_telegraf.sh` call local scripts from its own folder path.

## Files in this folder

- `setup_script_telegraf.sh` → main entry point for the Telegraf-based setup
- `telegraf_setup.sh` → installs and configures Telegraf
- `siem_setup.sh` → installs Elasticsearch, Kibana, and Filebeat
- `suricata_setup.sh` → installs Suricata
- `wazuh_setup.sh` → installs Wazuh Manager
- `falco_setup.sh` → installs Falco
- `setup_script.sh` → original setup script kept unchanged in the folder
- `docker-compose.yml` → existing compose file kept in the folder
- `suricata_temp.yaml` → existing Suricata template kept in the folder
- `System Resources Metrics.ndjson` → exported Kibana dashboard bundle imported automatically by Telegraf setup

## Supported installation flow

Run the setup from this folder with:

```bash
sudo bash setup_script_telegraf.sh
```

Recommended order inside the installer:

1. Install **SIEM** first.
2. Install other components you want to keep:
   - Suricata
   - Wazuh
   - Falco
3. Install **Telegraf**.

## Telegraf behavior

When Telegraf is installed, the script does the following:

- Parses Elasticsearch credentials from `/etc/filebeat/filebeat.yml`
- Removes old metrics components from the previous metrics path:
  - Metricbeat
  - Prometheus stack
  - OpenTelemetry collector metrics stack
- Installs Telegraf from the official InfluxData repository
- Writes `/etc/telegraf/telegraf.conf`
- Starts Telegraf and verifies that data reaches `telegraf-*`
- Generates `/root/telegraf-target-bootstrap.sh` to monitor remote target machines
- Imports `System Resources Metrics.ndjson` into Kibana
- Sets that dashboard as the default Kibana landing page

## Dashboard auto-load requirement

For the dashboard to load automatically, keep the file:

- `System Resources Metrics.ndjson`

in the **same folder** as:

- `telegraf_setup.sh`
- `setup_script_telegraf.sh`

This is already prepared in this updated folder.

## Notes

- Other working scripts are kept in the folder and were not removed.
- The Telegraf dashboard import is **best effort**:
  - if Kibana is reachable, the dashboard is imported automatically
  - if Kibana is not reachable yet, the rest of the Telegraf installation still completes
- The folder is now oriented to the **working Telegraf metrics path**, not the old Metricbeat / Prometheus / OTel metrics path.

## Quick checks after install

```bash
systemctl status elasticsearch kibana filebeat
systemctl status telegraf
curl -k -u elastic:YOUR_PASSWORD https://localhost:9200/_cat/indices/telegraf-*?v
```

Open Kibana:

```text
https://<your-server-ip>:5601
```

Expected result:

- Telegraf data available in `telegraf-*`
- **System Resources Metrics** imported
- Kibana opens that dashboard by default
