# FreeBSD-genmon-Updater

An xfce4-genmon-plugin to query and update freebsd and pkgs.

Instructions:
1. Install fgu-prefetch

	```sudo install -o root -g wheel -m 755 fgu-prefetch /usr/local/sbin```

2. Install fgu.cron

	```sudo install -o root -g wheel -m 644 fgu.cron /usr/local/etc/cron.d```
	
	```sudo service cron restart```

3. Install fgu-posix.sh

	```mkdir -p ~/bin```
	
	```cp fgu-posix.sh ~/bin```
	
	```chmod +x 755 ~/bin/fgu-posix.sh```

4. Prime the cache

    ```/usr/local/sbin/fgu-prefetch```
	
	(and let it finish)

5. Add a Generic Monitor instance to the panel, right-click>Properties
	- Command = /home/USER/bin/fgu-posix.sh
	- Label = (untick)
	- Period = 600s

