# FreeBSD-genmon-Updater

An xfce4-genmon-plugin script(s) to query and update freebsd and pkgs.

Instructions:
1. Ensure that AUTOCLEAN is not set to TRUE in /usr/local/etc/pkg.conf as
      this would delete all pre-fetched files

2. Install fgu-prefetch

	```sudo install -o root -g wheel -m 755 fgu-prefetch /usr/local/sbin```

3. Install fgu.cron

	```sudo install -o root -g wheel -m 644 fgu.cron /usr/local/etc/cron.d/fgu```
	
	```sudo service cron restart```

4. Install fgu-posix.sh

	```mkdir -p ~/bin```
	
	```cp fgu-posix.sh ~/bin```
	
	```chmod +x 755 ~/bin/fgu-posix.sh```

5. Prime the cache

    ```/usr/local/sbin/fgu-prefetch```
	
	(and let it finish)

6. Add a Generic Monitor instance to the panel, right-click>Properties
	- Command = /home/USER/bin/fgu-posix.sh
	- Label = (untick)
	- Period = 600s

