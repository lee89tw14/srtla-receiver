# irl-receiver

A self-hosted receiver for IRL streams: phones and encoders push SRT or bonded SRTLA, OBS pulls SRT, NOALBS reads the stats. Started as a fork of OpenIRL's `srtla-receiver` (now `openirl-relay`), maintained independently.

## Components

One image runs two processes under supervisord, built from these repos:

| Process | Repo | Role |
|---|---|---|
| `srtla_rec` | [lee89tw14/srtla-rec](https://github.com/lee89tw14/srtla-rec) | Takes SRTLA on 5000/udp from several links and forwards it as one SRT connection to sls |
| `sls` | [lee89tw14/srt-live-server](https://github.com/lee89tw14/srt-live-server) | The SRT server: publish 4001/udp, play 4000/udp, API and stats 8080/tcp |
| (library in sls) | [lee89tw14/srt](https://github.com/lee89tw14/srt) | libsrt with the SRTLA patches |

The web UI is a separate image, [lee89tw14/sls-web-ui](https://github.com/lee89tw14/sls-web-ui), started by the same compose file.

## Getting Started

### Install the Receiver

You need Docker with the compose plugin.

1. Make a directory and fetch the compose file and the settings template:
   ```shell
   mkdir irl-receiver && cd irl-receiver
   curl -LO https://raw.githubusercontent.com/lee89tw14/irl-receiver/main/docker-compose.yml
   curl -Lo .env https://raw.githubusercontent.com/lee89tw14/irl-receiver/main/.env.example
   ```
2. Adjust `.env` if you need other ports or want recording on. Every setting has a default.
3. Start it:
   ```shell
   docker compose up -d
   ```
4. Read the admin API key. sls prints it once, on its first start:
   ```shell
   docker compose logs receiver | grep 'admin API key'
   ```
   Keep it somewhere safe. The database and recordings live in `./data`.

To update, fetch `docker-compose.yml` again (it pins the image versions) and run `docker compose up -d`.

### Create First Publisher

Open the web UI at `http://<your-ip>:8123`, paste the API key and click **New pair**. Click a pair to see its SRTLA, SRT, Play and NOALBS URLs, each with a copy button.

### Old web UI

The old UI from OpenIRL (sls-management-ui 0.2.0) still runs next to the new one, at `http://<your-ip>:8124`, and the new UI links to it. It gets no more updates and is removed in irl-receiver 1.4.0. To turn it off now, delete the `COMPOSE_PROFILES=legacy-ui` line from `.env`, then run `docker compose rm -sf legacy-ui` and `docker compose up -d`.

#### Sending a Stream

##### SRTla

| Type    | URL                                                                     |
|---------|-------------------------------------------------------------------------|
| Schema  | `srtla://<your-ip>:5000?streamid=<publish-key>`                         |
| Example | `srtla://127.0.0.1:5000?streamid=live_7388b95f0a6c4f69954f4519f204a554` |

##### SRT

| Type    | URL                                                                   |
|---------|-----------------------------------------------------------------------|
| Schema  | `srt://<your-ip>:4001?streamid=<publish-key>`                         |
| Example | `srt://127.0.0.1:4001?streamid=live_7388b95f0a6c4f69954f4519f204a554` |

#### Receiving a Stream

##### SRT

| Type    | URL                                                                   |
|---------|-----------------------------------------------------------------------|
| Schema  | `srt://<your-ip>:4000?streamid=<play-key>`                            |
| Example | `srt://127.0.0.1:4000?streamid=play_60a0055a7fdb436d92fab3a943f5c55c` |

### Recording

Set `SLS_RECORD=on` in `.env` and run `docker compose up -d`. Every publish session is then written to `data/recordings/<play-key>/<UTC start time>.ts`, for example `data/recordings/play_60a0…/20261209-154049Z.ts`. The file holds exactly what the publisher sent, without remuxing; it plays in VLC or ffplay and imports into an editor as it is.

| Variable | Default | Meaning |
|---|---|---|
| `SLS_RECORD` | `off` | `on` or `off` |
| `SLS_RECORD_MAX_DAYS` | `7` | delete recordings older than this; `0` keeps them |
| `SLS_RECORD_MAX_GB` | `50` | delete the oldest recordings while the total is above this many GiB; `0` is no cap |

A 6 Mbit/s stream takes about 2.5 GiB per hour. Unset variables keep the defaults of the bundled `sls.conf`. If the disk fills up anyway, recording stops for that session and the stream goes on.

## Statistics Integration

The receiver provides a statistics interface that can be used for integration with tools like NOALBS (Node OBS Automatic Live Switching).

### Statistics Endpoint

| Type    | URL                                                                 |
|---------|---------------------------------------------------------------------|
| Schema  | `http://<your-ip>:8080/stats/<play-id>`                             |
| Example | `http://127.0.0.1:8080/stats/play_60a0055a7fdb436d92fab3a943f5c55c` |

### Statistics Endpoint Legacy (NOALBS version < 2.14.0)

| Type             | URL                                                                          |
|------------------|------------------------------------------------------------------------------|
| Schema (Legacy)  | `http://<your-ip>:8080/stats/<play-id>?legacy=1`                             |
| Example (Legacy) | `http://127.0.0.1:8080/stats/play_60a0055a7fdb436d92fab3a943f5c55c?legacy=1` |

### NOALBS Integration

To use the receiver with NOALBS, you can specify the statistics endpoint in your NOALBS configuration. This allows
for automatic scene switching based on stream metrics.
Example NOALBS configuration:

```json
{
   # rest of the config ...
      "switcher": {
         # rest of the config ...
            "streamServers": [
                {
                  "streamServer": {
                     "type": "OpenIRL",
                     "statsUrl": "http://127.0.0.1:8080/stats/play_60a0055a7fdb436d92fab3a943f5c55c"
                  },
                  "name": "Stream",
                  "priority": 0,
                  "enabled": true
               }
            ]
         # rest of the config ...
      }
   # rest of the config ...
}
```
<details>
<summary>NOLABS Version < 2.14.0</summary>

```json
{
   # rest of the config ...
      "switcher": {
         # rest of the config ...
            "streamServers": [
                {
                  "streamServer": {
                     "type": "SrtLiveServer",
                     "statsUrl": "http://127.0.0.1:8080/stats/play_60a0055a7fdb436d92fab3a943f5c55c?legacy=1",
                     "publisher": "live"
                  },
                  "name": "Stream",
                  "priority": 0,
                  "enabled": true
               }
            ]
         # rest of the config ...
      }
   # rest of the config ...
}
```

</details>

## Troubleshooting

If something does not work, check that:

- All required ports (5000/udp, 4000/udp, 4001/udp, 8080/tcp) are accessible
- Stream IDs are correctly formatted
- Your firewall settings allow UDP traffic on the configured ports

## Contributing

Contributions to the project are welcome! Please open a pull request on GitHub. The issue tracker of this fork is disabled.
