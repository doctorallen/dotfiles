# One entry point for every OS: macOS, Linux and WSL run install.sh,
# native Windows runs install.ps1.

ifeq ($(OS),Windows_NT)
RUN     := powershell -NoProfile -ExecutionPolicy Bypass -File install.ps1
DRY_RUN := $(RUN) install -DryRun
else
RUN     := bash install.sh
DRY_RUN := $(RUN) -n install
endif

.DEFAULT_GOAL := help

help: ## Show this help
	@echo "Usage: make <target>"
	@echo
	@echo "  install    Symlink everything into place, then fetch dependencies"
	@echo "  dry-run    Show what 'make install' would do, without changing anything"
	@echo "  deps       Fetch oh-my-zsh, powerlevel10k and the vim plugins"
	@echo "  update     Pull this repo, then update oh-my-zsh, the prompt and plugins"
	@echo "  link       Symlink the configs, backing up whatever is already there"
	@echo "  status     Show what is linked, what differs and what is missing"
	@echo "  doctor     Check links, tools and settings, and say how to fix them"
	@echo "  unlink     Remove the symlinks"
	@echo "  packages   Install the base packages for this OS (brew / apt / winget)"
	@echo "  shell      Make zsh your login shell"
	@echo "  fonts      Install the Hack Nerd Font that the prompt's icons need"
	@echo "  ghostty    Install the Ghostty terminal and link its config"
	@echo "  theme      Choose the colors everywhere (or: make theme NAME=lcars)"
	@echo "  signing    Sign git commits with your SSH key"
	@echo "  tour       Show what this setup includes and how to use it"
	@echo "  test       Try all of this out in a throwaway home folder"

install:
	@$(RUN) install

dry-run:
	@$(DRY_RUN)

deps:
	@$(RUN) deps

update:
	@$(RUN) update

link:
	@$(RUN) link

status:
	@$(RUN) status

doctor:
	@$(RUN) doctor

unlink:
	@$(RUN) unlink

packages:
	@$(RUN) packages

shell:
	@$(RUN) shell

fonts:
	@$(RUN) fonts

ghostty:
	@$(RUN) ghostty

theme:
	@$(RUN) theme $(NAME)

signing:
	@$(RUN) signing

tour:
	@$(RUN) tour

test:
	@bash scripts/test.sh

.PHONY: help install dry-run deps update link status doctor unlink packages shell fonts ghostty theme signing tour test
