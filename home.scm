;; This "home-environment" file can be passed to 'guix home reconfigure'
;; to reproduce the content of your profile.  This is "symbolic": it only
;; specifies package names.  To reproduce the exact same profile, you also
;; need to capture the channels being used, as returned by "guix describe".
;; See the "Replicating Guix" section in the manual.

(use-modules (gnu home)
	     (gnu packages)
	     (gnu packages haskell-apps)
	     (gnu home services)
	     (gnu home services shepherd)
	     (gnu home services shells)
	     (gnu home services desktop)
	     (gnu home services sound)
	     (gnu home services ssh)
	     (gnu packages xdisorg)
             (guix gexp))

(define (kmonad-shepherd-service name config)
  (shepherd-service
   (provision (list name))
   (documentation "Run kmonad.")
   (start #~(make-forkexec-constructor
             (list #$(file-append kmonad "/bin/kmonad")
                   "-l" "warn"
                   #$config)))
   (stop #~(make-kill-destructor))))

(define kmonad-services
  (simple-service
   'kmonad-services
   home-shepherd-service-type
   (list (kmonad-shepherd-service 'kmonad-laptop
                                  (local-file "files/kmonad/kconf.kbd"))
         ;; Started by the udev rule in modules/services.scm when the
         ;; Keychron is plugged in.
         (shepherd-service
          (inherit (kmonad-shepherd-service
                    'kmonad-blue
                    (local-file "files/kmonad/kconf-blue.kbd")))
          (auto-start? #f)))))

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
	    kmonad-services
	    ;; Use packages straight from the working tree, so updating them
	    ;; doesn't require a 'guix pull'.
	    (simple-service 'guix-package-path
			    home-environment-variables-service-type
			    '(("GUIX_PACKAGE_PATH" . "$HOME/guix-packages/modules")))
	    ;; Session D-Bus + PipeWire: needed for screen sharing via
	    ;; xdg-desktop-portal-wlr (and for audio).
	    (service home-dbus-service-type)
	    (service home-pipewire-service-type)
	    ;; Remembers key passphrases; keys are added on first use via
	    ;; AddKeysToAgent in ~/.ssh/config.
	    (service home-ssh-agent-service-type)
	    ;; Dotfiles kept in this repo, linked into ~/.config.
	    (service home-xdg-configuration-files-service-type
		     `(("foot/foot.ini" ,(local-file "files/foot/foot.ini"))
		       ("sway/config" ,(local-file "files/sway/config"))
		       ;; #:recursive? keeps the executable bit.
		       ("sway/toggle-record.sh"
			,(local-file "files/sway/toggle-record.sh"
				     #:recursive? #t))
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


