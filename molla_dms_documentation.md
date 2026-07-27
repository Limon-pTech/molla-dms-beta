
## App Build Command
### For Live Server
```
flutter build apk --release --obfuscate --split-debug-info=build/debug-info --split-per-abi --tree-shake-icons --dart-define=API_BASE_URL=http://69.162.96.114:3000
```

### For Development Server
```
flutter build apk --release --obfuscate --split-debug-info=build/debug-info --split-per-abi --tree-shake-icons --dart-define=API_BASE_URL=http://203.83.165.85:3000
```

## Devlopment Server Access

```
IP: 203.83.165.85
Username: root
Password: ptechdev
Port: 26002

ssh root@203.83.165.85 -p 26002
```

### Deploy Updated Version
```
rm -r /usr/dms/
unzip dms.zip
cd dms/server
cp .env.example .env
nano .env
bun install

bun run index.ts
```


## Installation
### Install BunJS & Create DMS Service
```
root@host:/usr/dms/server# source /root/.bashrc
root@host:/usr/dms/server# bun install
root@host:/usr/dms/server# which bun
root@host:/usr/dms/server# sudo ln -sf /root/.bun/bin/bun /usr/local/bin/bun
root@host:/usr/dms/server# sudo nano /etc/systemd/system/dms.service
```
### Service
```
[Unit]
Description=DMS Bun Service
After=network.target

[Service]
Type=simple
ExecStart=/usr/local/bin/bun run /usr/dms/server/index.ts
WorkingDirectory=/usr/dms/server
Restart=always
RestartSec=3

Environment=NODE_ENV=production
EnvironmentFile=/usr/dms/server/.env

[Install]
WantedBy=multi-user.target
```

### Service Commands
```
root@host:/usr/dms/server# sudo systemctl daemon-reload
root@host:/usr/dms/server# sudo systemctl restart dms.service
root@host:/usr/dms/server# sudo systemctl status dms.service
root@host:/usr/dms/server# sudo systemctl enable dms.service
root@host:/usr/dms/server# sudo systemctl stop dms.service
```

### Check Journal
```
journalctl -u dms.service -n 30 --no-pager
```

## Live Server Access

### SSH Access
```
IP: 69.162.96.114
Username: root
Password: FcsrTmJ9RAWwJHDy
Port: 22

ssh root@69.162.96.114 -p 22
```

### DBA Password
```
MoLl@mlmAerpdb45A*D2K#
```


