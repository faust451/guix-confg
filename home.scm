;; This "home-environment" file can be passed to 'guix home reconfigure'
;; to reproduce the content of your profile.  This is "symbolic": it only
;; specifies package names.  To reproduce the exact same profile, you also
;; need to capture the channels being used, as returned by "guix describe".
;; See the "Replicating Guix" section in the manual.

(use-modules (gnu home)
	     (gnu packages)
	     (gnu packages haskell-apps)
	     (gnu packages terminals)
	     (gnu home services)
	     (gnu home services shepherd)
	     (gnu home services shells)
	     (gnu home services desktop)
	     (gnu home services sound)
	     (gnu packages xdisorg)
             (guix gexp))

(define kmonad-laptop-service
  (simple-service
    'kmonad-laptop-service
    home-shepherd-service-type
    (list
     (shepherd-service
      (provision '(kmonad-laptop))
      (requirement '()) ; optionally add 'user-login' etc.
      (documentation "Run kmonad for the laptop keyboard.")
      (start #~(make-forkexec-constructor
                (list #$(file-append kmonad "/bin/kmonad")
		      "-l" "warn"
                      (string-append (getenv "HOME") "/.config/kmonad/kconf.kbd"))))
      (stop #~(make-kill-destructor))))))

(define kmonad-blue-service
  (simple-service
    'kmonad-blue-service
    home-shepherd-service-type
    (list
     (shepherd-service
      (provision '(kmonad-blue))
      (requirement '()) ; optionally add 'user-login' etc.
      (documentation "Run kmonad for the blue keyboard.")
      (start #~(make-forkexec-constructor
                (list #$(file-append kmonad "/bin/kmonad")
		      "-l" "warn"
                      (string-append (getenv "HOME") "/.config/kmonad/kconf-blue.kbd"))))
      (stop #~(make-kill-destructor))))))

(define foot-service
  (simple-service
   'foot-service
   home-shepherd-service-type
   (list
    (shepherd-service
     (provision '(foot))
     (requirement '())		    ; optionally add 'user-login' etc.
     (documentation "Run foot server")
     (start #~(make-forkexec-constructor
               (list #$(file-append foot "/bin/foot")
                     "--server" "-d" "info"
		     "-c" (string-append (getenv "HOME") "/.config/foot/foot.ini"))
	       #:environment-variables
               (append
		(default-environment-variables)
		(filter string?
			(map (lambda (var)
			       (let ((val (getenv var)))
				 (and val (string-append var "=" val))))
			     '("SWAYSOCK" "WAYLAND_DISPLAY" "XDG_RUNTIME_DIR"))))))
     (stop #~(make-kill-destructor))))))

(define zsh-config
   (plain-file "zshrc-config"
	       "eval \"$(zoxide init zsh)\""))

(home-environment
  ;; Below is the list of packages that will show up in your
  ;; Home profile, under ~/.guix-home/profile.
  (packages (specifications->packages
	     (list "xdg-desktop-portal-wlr"
                   "xdg-desktop-portal"
                   "xdg-desktop-portal-gtk"
                   "curl"
		   "kmonad"
		   "wlsunset"
                   "tio"
                   "git"
                   "librewolf"
                   "tree"
                   "file"
                   "zsh"
                   "ncurses"
                   "slurp"
                   "grim"
                   "wl-clipboard"
                   "the-silver-searcher"
                   "wireplumber"
                   "unzip"
                   "dmenu"
                   "vim"
                   "rlwrap"
		   "coreutils"
		   "zoxide"
		   "fzf"
                   "screen"
                   "openssh"
                   "font-jetbrains-mono"
                   "pamixer"
                   "brightnessctl"
                   "setxkbmap"
		   "foot"
                   "st")))

  ;; Below is the list of Home services.  To search for available
  ;; services, run 'guix home search KEYWORD' in a terminal.
 
 
  (services
   (append (list
	    kmonad-laptop-service
	    kmonad-blue-service
	    foot-service
	    ;; Session D-Bus + PipeWire: needed for screen sharing via
	    ;; xdg-desktop-portal-wlr (and for audio).
	    (service home-dbus-service-type)
	    (service home-pipewire-service-type)
	    ;; Dotfiles kept in this repo, linked into ~/.config.
	    (service home-xdg-configuration-files-service-type
		     `(("foot/foot.ini" ,(local-file "files/foot/foot.ini"))
		       ("kmonad/kconf.kbd" ,(local-file "files/kmonad/kconf.kbd"))
		       ("kmonad/kconf-blue.kbd"
			,(local-file "files/kmonad/kconf-blue.kbd"))
		       ("xdg-desktop-portal/portals.conf"
			,(local-file "files/xdg-desktop-portal/portals.conf"))))
	    (service home-zsh-service-type
		     (home-zsh-configuration
		       (zshrc (list zsh-config
				    (plain-file "zshrc-ohmyzsh"
						(string-append
						 "ZSH_THEME=\"robbyrussell\"\n"
						 "source ~/.oh-my-zsh/oh-my-zsh.sh"))))))
	    (service home-bash-service-type
                     (home-bash-configuration
                       (aliases '(("grep" . "grep --color=auto")
                                  ("ip" . "ip -color=auto")
                                  ("ll" . "ls -l")
                                  ("ls" . "ls -p --color=auto")))
		       (bashrc (list
				(plain-file "bashrc-zoxide"
					    "eval \"$(zoxide init bash)\"")))
                       (bash-profile (list (local-file
                                            "/home/moon/.config/guix/files/.bash_profile"
                                            "bash_profile"))))))
           %base-home-services)))


