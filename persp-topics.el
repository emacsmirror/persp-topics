;;; persp-topics.el --- Create and use perspective topics  -*- lexical-binding:t -*-

;; Author: Erica Lina Qi (Zenie) <EricaLinaQi@posteo.com>
;; Copyright (C) 2025 Erica Lina Qi <EricaLinaQi@posteo.com>
;;
;; Package-Requires: ((emacs "29.1") (f "20241003.1131") (grid-select "0.9") (perspective "20261006.2017"))
;; Keywords: workspace, convenience, frames
;; URL: https://codeberg.org/ZeniesQis/persp-topics.git
;; Version: 0.5
;; SPDX-License-Identifier: GPL-2.0-or-later
;; Separator: -

;; This program is free software; you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.

;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <https://www.gnu.org/licenses/>.

;;; Commentary:
;;
;; This code was inspired by Xmonad topics. A topic there is a desktop
;; definiton. It has a name, a working directory and a list of things
;; that should be run there. The first time you go to that desktop
;; everything magically starts up. From then on, you get there the same
;; way, but if the desktop is not empty, nothing new happens.
;;
;; Persp-Topics are similar. They don't exist until you ask for them,
;; and when you do they start-up and configure themselves as you've
;; defined them. As long as the persp is alive it will just go back to
;; it. If you kill the persp then it will be recreated the next time
;; you ask for it.
;;
;; This automates the creation of perpsectives a little bit. I had a few
;; generic functions I would use, but there was a litter of variants.
;; This replaces the need to create new functions, and makes them easier
;; to manage.
;;
;; Each topic has a name, path and list of spawn items. A spawn item is
;; a function or shell command, arguments, as well as 3 additional
;; functions. A prefix function, a split function and a move function
;; which occur in that order before the actual function is called with
;; any arguments it is given.
;;
;; There is also a list of spawn-templates which can be shared by
;; topics. Instead of specifying :spawn items within each topic
;; definition, specify a :spawn-template name. (:spawn-template . <name of
;; template>)  A spawn template is as simple as a the spawn section of
;; a topic with a name.
;;
;; The spawn templates enable another feature, Quick Topics. A Quick
;; Topic is generated without a definition, on the spot. It only needs a
;; name, a directory, and a Spawn template chocie. This makes it easy
;; to create a perspective on the random thing you just cloned, or some
;; birectory that you haven't gotten around to adding to your topics
;; list.
;;
;; This is a really simple tool. It could be combined with fancier things.
;; I like that it is simple. There is nothing to manage
;; other than the topic entries, and they do all I need so I don't need
;; to write code for each new topic I dream up. It would be easy to plug
;; in your own functions to do about anything. Have at it if you like.
;;
;; Arguments are not fancy for a shell command it's just a string of
;; whatever you want. For elisp functions it gets more complicated and
;; I didn't worry about it. So far all I want them for is to do a
;; find-file or Dired which is just a single string argument.
;;
;;
;; There might be a better design for this, but this was easy. I like
;; the readability of the keywords which make it clear what everything
;; is supposed to be doing.
;;
;; The prefix, split and move functions could easily be misused for
;; otherthings, and of course you could write your own functions which
;; do all sorts of things. The idea was just to simplify the
;; specifications for these things and make it easy to select them.
;;
;; If you select one that already exists it will just take you there,
;; and if it doesn't exist yet then it will create it.
;;
;; Choosing a topic is a simple select grid by name.
;; persp-topics-select-and-go.  This uses another Xmonad inspired Emacs Package
;; called grid-select.
;;
;; The function persp-topics-persp-switch also gives access to topics, quick topics
;; and killing of perspectives.
;;
;; Changing the fonts and column width desired for the topics grid
;; select can be set to the variables persp-topics-ts-grid-face, persp-topics-ts-current-face,
;; and persp-topics-ts-empty-face, persp-topics-ts-column-width.
;;
;; Changing the fonts and column width desired for the Persp-switch
;; grid select can be set to the variables persp-topics-ps-grid-face,
;; persp-topics-ps-current-face, and persp-topics-ps-empty-face, persp-topics-ps-column-width.
;;
;; In addition to everything else, I wanted a better experience with
;; Readme files. Markdown to be specific. The templates have the
;; ability to find a README.md or .org and load them as wished.
;; I wished for markdown files to be loaded as Org files. So that works.
;; Along the way a few other useful functions fell out.
;;
;; - find-readme - for the templates.
;; - md-buffer->org - Because I could.
;; - md-region->org - Because it was easy after buffer->org.
;; - shell-command-on-buffer - because I needed it above.
;; - find-file-md-as-org  Does the work for find-readme.
;; - md->org - converts files. - I started there.
;;
;; Additionally, similar to find-readme is `persp-topics-find-el' which will try
;; to find a .el file named after the basename of the path. Failing that
;; it will open the first el file it finds. It works well a good percentage
;; of the time.
;;
;;;; The following interactive functions are provided. The persp-switch
;; selection also provides choices which lead to the 3 others. Select
;; and go provides access to quick topics.
;;
;;  persp-topics-persp-switch
;;  persp-topics-select-and-go
;;  persp-topics-quick-topic
;;  persp-topics-persp-kill
;;
;;  The following functions are for helping out with templates.
;;
;;  - persp-topics-find-readme - find an org or md readme, optionally convert md.
;;  - persp-topics-jump-to-register  - Jump-to-register but also jump to the
;;                         perspecive where the buffer with marker is.
;;  - persp-topics-eshell      - Create an eshell with the perspective number at
;;                   time of creation.
;;  - persp-topics-shell - Create an shell with the perspective name.
;;
;;
;;  The following function does not use perspectives but allows
;;  persp-topic-templates to be run without creating a perspective.
;;  The default is to use the `default-directory' but the non interactive
;;  function `persp-topics-spawn-in-dir' allows any template to be spawned in the directory
;;  given.
;;
;;  persp-topics-select-template-and-spawn

;;; Code:

(require 'perspective)
(require 'grid-select)
(require 'dired)
(require 'map)

(defvar persp-topics-post-create-hook nil
  "Hooks to run at the end of creating a perspective.")

(defvar persp-topics-show-only-inactive t
  "Reduce the `persp-topics' menu by removing active topics.")

(defvar persp-topics-dired-ask-before-switching nil
  "Behavior for `persp-topics-quick-topic' called from Dired.
What to do when it finds an existing perspective. This happens if a
perspective with the same base name as the file or directory being
visited already exists.

If true it will ask before switching and allow the input of a new name.
if false it will simply switch to that perspective.")

(defvar persp-topics-select-by-group nil
  "Select topics by their groups.")

(defvar persp-topics-topic-groups-auto-select 1
  "Turn auto-select on or off for the topic group `grid-select'.
On is 1 or greater, off is 0 or less, nil lets `grid-select' decide.")

(defvar persp-topics-topic-groups-action-list '((Quick! . persp-topics-quick-topic)
                                    (All! . persp-topics-select-and-go))
  "Action list for the topic-groups grid-select.")

(defvar persp-topics-persp-switch-action-list '((Topics! . persp-topics-select-and-go)
                                    (Quick! . persp-topics-quick-topic)
                                    (Kill! . persp-topics-persp-kill))
  "The action list to append to the `persp-topics-persp-switch' `grid-select'.
The Key values here will be shown along with the active perspective names
and will call the functions given if chosen.")

(defvar persp-topics-action-list '((Quick! . persp-topics-quick-topic))
  "The action list to append to the persp-topics-persp-topics grid-select.
The Key values here will be shown along with the active perspective names
and will call the functions given if chosen.")

(defvar persp-topics-persp-switch-auto-select nil
  "Turns auto-select on or off for the `persp-switch' `grid-select'.
On is 1 or greater, off is 0 or less, nil lets `grid-select' decide")

(defvar persp-topics-auto-select nil
  "Turns auto-select on or off for the `persp-topics' grid-selects.
Affects both topic and template selection.
On is 1 or greater, off is 0 or less, nil lets `grid-select' decide.")

;; Topics grid-select settings
(defvar persp-topics-ts-column-width nil
  "Column width for `grid-select'. If nil, the `grid-select' default is used.")

(defvar persp-topics-ts-grid-face 'grid-select-grid-face3
  "The font for the grid select grid.")

(defvar persp-topics-ts-current-face 'grid-select-current-face3
  "The font for the current cell in the select grid.")

(defvar persp-topics-ts-empty-face 'grid-select-empty-face3
  "The font for the empty cells in the select grid.")

;; warning faces for persp-kill The Larger size
(defvar persp-topics-ps-grid-warning-face 'grid-select-grid-warning-faceL
  "The warning font for the grid select grid.")

(defvar persp-topics-ps-current-warning-face 'grid-select-current-warning-faceL
  "The warning-font for the current cell in the select grid.")

(defvar persp-topics-ps-empty-warning-face 'grid-select-empty-warning-faceL
  "The warning font for the empty cells in the select grid.")

;; Persp-Switch grid-select settings
(defvar persp-topics-ps-column-width 18
  "Column width for the `persp-switch' `grid-select'.
If nil, the `grid-select' default is used.")

(defvar persp-topics-ps-grid-face 'grid-select-grid-face4
  "The font for the grid persp-switchselect grid.")

(defvar persp-topics-ps-current-face 'grid-select-current-face4
  "The font for the current cell in the `persp-switch' select grid.")

(defvar persp-topics-ps-empty-face 'grid-select-empty-face4
  "The font for the empty cells in the `persp-switch' select grid.")

(defvar persp-topics-prefix-key "C-c C-d"
  "Prefix key for `persp-topics' keymap.")

;; "t" is a good place to put the map if you go this route.
(defvar persp-topics-persp-keymap-prefix-key nil ;;"t"
  "Prefix key to put the `persp-topics' keymap in the `perspective-map'.")

(defvar persp-topics-bind-keys-to-perspective-map t
  "If non-nil bind persp-topics functions directly into the `perspective-map'.
Setting `persp-topics-persp-keymap-prefix-key' negates this choice.")

(defvar-keymap persp-topics-map
  :doc "A keymap of Persp-topics actions."
  :name "Persp-Topics"
  "s" #'persp-topics-persp-switch
  "t" #'persp-topics-select-and-go
  "g" #'persp-topics-select-by-group
  "c" #'persp-topics-persp-kill
  "k" #'persp-topics-persp-kill-this
  "r" #'persp-topics-find-readme-org
  "q" #'persp-topics-quick-topic
  "S" #'persp-topics-select-template-and-spawn)

;; Add the same functions directly into the perspective
;; keymap function if prefix is not set, and bind-keys is.
(if (and persp-topics-bind-keys-to-perspective-map
         (not persp-topics-persp-keymap-prefix-key))
    (bind-keys :map perspective-map
      ("S" . persp-topics-persp-switch)
      ("t" . persp-topics-select-and-go)
      ("T" . persp-topics-select-by-group)
      ("q" . persp-topics-quick-topic)
      ("C" . persp-topics-persp-kill)
      ("K" . persp-topics-persp-kill-this)
      ("R" . persp-topics-find-readme-org)
      ("C-t" . persp-topics-select-template-and-spawn)))

(when persp-topics-persp-keymap-prefix-key
  (define-key 'perspective-map
    (kbd persp-topics-persp-keymap-prefix-key) persp-topics-map))

(when persp-topics-prefix-key
  (global-set-key (kbd persp-topics-prefix-key) persp-topics-map))

(defvar persp-topics
  '(((:name . "test-with-template")
     (:dir . "~/play")
     (:spawn-template . test))

    ((:name . "test")
     (:dir . "~/play")
     (:spawn . (((:fn . dired)
                 (:args . "."))
                ((:shell . ls)
                 (:args . "-lathp | head")
                 (:split-fn . split-window-horizontally)
                 (:move-fn . windmove-right))
                ((:fn . eshell)
                 (:split-fn . split-window-vertically)))))

    )

  "A list of perspective topics for the use of creating perspectives.")

;;-------------------------------------------------------------------
;; Spawn Template Definitions
;;-------------------------------------------------------------------

(defvar persp-topics-spawn-templates
  '(((:name . startup-gnu-rrepo)
     (:quick . nil)
     (:spawn . (((:fn . persp-topics-gnu-splash))
                ((:split-fn . split-window-right))
                ((:fn . rrepo-installed-list)))))

    ((:name . startup-dash-rrepo)
     (:quick . nil)
     (:spawn . (((:fn . dashboard-startup))
                ((:split-fn . split-window-right))
                ((:fn . rrepo-installed-list)))))

    ((:name . readme.org.md-dired)
     (:quick . t)
     (:spawn . (((:spawn-template . readme.org.md))
                ((:spawn-template . dired-eshell-v)))))

    ;; Reads either README.md or README.org.
    ;; Converts markdown to org on load.
    ;; Requires pandoc.
    ((:name . readme-dired)
     (:quick . t)
     (:spawn . (((:spawn-template . readme))
                ((:spawn-template . dired-eshell-v)))))

    ;; Find a README.md or README.org.
    ;; if markdown is found, convert it to org
    ;; on load. Does not create an org file.
    ((:name . readme)
     (:quick . t)
     (:spawn . (((:fn . persp-topics-find-readme)
                 (:args . t)))))

    ;; Dont care. Find the readme md or org.
    ((:name . readme.org.md)
     (:spawn . (((:fn . persp-topics-find-readme)))))

    ((:name . elisp-dev)
     (:quick . t)
     (:spawn . (((:fn . persp-topics-find-el))
                ((:spawn-template . readme))
                ((:spawn-template . ielm-right)))))

    ;; dired and eshell side-by-side.
    ((:name . dired-eshell)
     (:quick . t)
     (:spawn . (((:fn . dired)
                 (:args . "."))
                ((:fn . eshell)
                 (:split-fn . split-window-right)
                 (:move-fn . windmove-right)))))

    ;; This leaves the scratch buffer on the left
    ;; and splits dired and ielm on the right.
    ((:name . dired-ielm)
     (:quick . t)
     (:spawn . (((:fn . dired)
                 (:args . ".")
                 (:split-fn . split-window-right)
                 (:move-fn . windmove-right))
                ((:fn . ielm)
                 (:split-fn . split-window-below)
                 (:move-fn . windmove-down))
                ((:move-fn . windmove-up)))) )

    ;; This leaves the scratch buffer on the left
    ;; and splits dired and ielm on the right.
    ((:name . dired-ielm)
     (:spawn . (((:fn . dired)
                 (:args . ".")
                 (:split-fn . split-window-right)
                 (:move-fn . windmove-right))
                ((:fn . ielm)
                 (:split-fn . split-window-below)
                 (:move-fn . windmove-down))
                ((:move-fn . windmove-up)))) )

    ;; split the window below with eshell above
    ;; and ielm below.
    ((:name . eshell-ielm-v)
     (:spawn . (((:fn . eshell)
                 (:args . ".")
                 (:split-fn . split-window-right)
                 (:move-fn . windmove-right))
                ((:fn . ielm)
                 (:split-fn . split-window-below)
                 (:move-fn . windmove-down))
                ((:move-fn . windmove-up)))))

    ((:name . dired-eshell-v)
     (:spawn . (((:fn . dired)
                 (:args . ".")
                 (:split-fn . split-window-right)
                 (:move-fn . windmove-right))
                ((:fn . eshell)
                 (:split-fn . split-window-below)
                 (:move-fn . windmove-down))
                ((:move-fn . windmove-up)))))

    ;; splits the window right, opens ielm there
    ;; and then moves back.
    ((:name . ielm-right)
     (:quick . t)
     (:spawn . (((:fn . ielm)
                 (:split-fn . split-window-right)
                 (:move-fn . windmove-right))
                ((:move-fn . windmove-left))
                ((:fn . magit-status)))))

    ;; dired and eshell with magit.
    ((:name . dired-magit)
     (:quick . t)
     (:spawn . ((:spawn-template . dired-eshell)
                ((:fn . magit-status)))))

    ((:name . Mu4e)
     (:spawn . (((:fn . mu4e)))))

    ((:name . Mastodon)
     (:spawn . (((:fn . mastodon)
                 (:split-fn . split-window-right)))))

    ((:name . Elfeed)
     (:spawn . (((:fn . elfeed)
                 (:split-fn . split-window-right)))))

    ((:name . Play-Emms)
     (:spawn . (((:fn . emms-ext-start-music-daemon))
                ((:fn . emms-browser)
                 (:split-fn . split-window-right))
                ((:fn . emms-playlist-mode-go)
                 (:split-fn . split-window-right))
                ((:fn . emms-lock-queue)))))

    ((:name . startup-gnu-rrepo)
     (:quick . nil)
     (:spawn . (((:fn . fancy-startup-screen))
                ((:split-fn . split-window-right))
                ((:fn . rrepo-installed-list)))))

    ((:name . startup-dash-rrepo)
     (:quick . nil)
     (:spawn . (((:fn . dashboard-startup))
                ((:split-fn . split-window-right))
                ((:fn . rrepo-installed-list)))))

    ((:name . test)
     ( ((:shell . ls)
        (:args . "-lathp | head")
        (:spawn-template . dired-eshell-v)))))

  "A list of spawn templates for common window and applications.")


;;------------------------------------------------------------
;; For Dired
;;------------------------------------------------------------

(defun persp-topics-dired-quick-topic ()
  "In Dired, create a perspective using a Quick-topic.
If the current entry is a directory use that, if not
Use the parent directory.

Search `persp-topics' for the directory, if found go to that topic.

Derive the perspective name from the base of the directory
If the perspective exists ask to go there or get an unused name.

Finally, do `persp-topics-quick-topic' using the name and directory."
  (interactive nil dired-mode)
  (let* ((current-parent (substring dired-directory
                                    0 (1- (length dired-directory))))
         (current-file (dired-get-file-for-visit))
         (directory (if (f-directory? current-file)
                        current-file
                      current-parent))
         (topic (persp-topics-find :dir directory))
         (persp-name  (file-name-base directory))
         (is-persp (persp-topics-is-name-a-persp persp-name)))

    (if topic
        (persp-topics-goto topic)
      (if is-persp
          (if persp-topics-dired-ask-before-switching
              (if (yes-or-no-p
                   (format "Perspective with name, %s exists. Go there ?" persp-name))
                  (persp-switch persp-name)
                (persp-topics-quick-topic (persp-topics-get-unused-persp-name persp-name) directory))
            (persp-switch persp-name))
        (persp-topics-quick-topic persp-name directory)))))

(defun persp-topics-get-unused-persp-name (name)
  "Prompt for a new perspective NAME, ensure it doesn't exist."
  (let ((new-name (read-no-blanks-input
                   "Enter Perspective Name: " name)))

    (if (persp-topics-is-name-a-persp new-name)
        (persp-topics-get-unused-persp-name new-name)
      new-name)))

;;------------------------------------------------------------
;; Add an action to the persp-topics action list.
;;-----------------------------------------------------------

(defun persp-topics-ensure-action (action)
  "Given an ACTION, ensure that it has an entry in the `persp-topics-action-list'.
ACTION should be a cons with the menu item as the key and function as
the value."
  (setq persp-topics-action-list
        (grid-select-ensure-action persp-topics-action-list action)))

;;-----------------------------------------------------------
;; Interactive functions.
;;-----------------------------------------------------------

(defun persp-topics-persp-kill-this ()
  "Kill the current perspective."
  (persp-kill (persp-current-name)))

(defun persp-topics-select-and-go (&optional group-name all)
  "Select and go by GROUP-NAME, or the full-list.
If true ALL will display both active and inactive topics
over-riding the setting of `persp-topics-show-only-inactive'."
  (interactive)
  (let* ((all (or all
                  (not persp-topics-show-only-inactive)))
         (names (cond
                 (group-name (persp-topics-inactive-or-all
                              (persp-topics-names-in-group group-name)
                              all))
                 (persp-topics-select-by-group (persp-topics-group-names))
                 (t (persp-topics-inactive-or-all
                     (persp-topics-names persp-topics)
                     all))))

         (select-by-group (and persp-topics-select-by-group
                               (not group-name))))

    (if select-by-group
        (persp-topics-select-group names)
      (persp-topics--select-and-go names))))

(defun persp-topics-select-by-group ()
  "Select and go directly by groups."
  (interactive)
  (persp-topics-select-group (persp-topics-group-names)))

(defun persp-topics-select-group (names)
  "Select a topic group of NAMES.
Creates a select grid for choosing from a list of names in a group.
Incorporates the group action list and has recent g,wroup history."
  (message "Select a Topic Group.")
  (grid-select :items  names
               :action #'persp-topics-select-and-go
               :action-list persp-topics-topic-groups-action-list
               :column-width persp-topics-ts-column-width
               :history-key :persp-topic-group
               :auto-select persp-topics-topic-groups-auto-select
               :grid-face persp-topics-ts-grid-face
               :current-face persp-topics-ps-current-face
               :empty-face persp-topics-ts-empty-face))

(defun persp-topics--select-and-go (&optional topic-names all)
  "Select a topic and go to, or create that perspective.
Use TOPIC-NAMES if given. otherwise retrieve names from `persp-topics'
By default only displays inactive topics according to
`persp-topics-show-only-inactive'. Set ALL to true to see all
Topic names."
  (interactive)
  (let* ((names (or topic-names
                    (persp-topics-inactive-or-all
                     (persp-topics-names persp-topics)
                     all))))

    (message "Select a Topic and go.")
    (grid-select  :items names
                  :action 'persp-topics-goto-named
                  :action-list persp-topics-action-list
                  :history-key :persp-topics
                  :current-item (persp-current-name)
                  :column-width persp-topics-ts-column-width
                  :auto-select persp-topics-auto-select
                  :grid-face persp-topics-ts-grid-face
                  :current-face persp-topics-ts-current-face
                  :empty-face persp-topics-ts-empty-face)))

(defun persp-topics-quick-topic (&optional name dir template)
  "Switch/create Perspective with NAME.
On creation use DIR as the working directory.
TEMPLATE indicates the Spawn template to use.
All parameters will be prompted for if not given."
  (interactive)
  (let ((name (or name (read-no-blanks-input "Perspective Name: ")))
        (dir (or dir (read-directory-name "Default Directory: ")))
        (template (or template
                      (persp-topics-select-quick-template))))
    (when (and name dir template)
      (persp-topics-goto (persp-topics-make-default-topic name dir template)))))

(defun persp-topics-persp-switch ()
  "The same as `persp-switch' but with defineable actions.
By default the actions are Topics, Quick and Kill. This makes it easy to
select a topic and go, create a new quick topic or kill a perspective
you are done with."
  (interactive)
  (message "Switch Perspectives.")
  (grid-select :items  (persp-names)
               :action 'persp-switch
               :action-list persp-topics-persp-switch-action-list
               :column-width persp-topics-ps-column-width
               :history-key :persp
               :current-item (persp-current-name)
               :auto-select persp-topics-persp-switch-auto-select
               :grid-face persp-topics-ps-grid-face
               :current-face persp-topics-ps-current-face
               :empty-face persp-topics-ps-empty-face))

(defun persp-topics-persp-kill ()
  "A recursive function to select and kill perspectives."
  (interactive)
  (message "Kill perspectives.")
  (when  (grid-select :items (persp-names)
                      :action 'persp-kill
                      :column-width persp-topics-ps-column-width
                      :grid-face persp-topics-ps-grid-warning-face
                      :current-face persp-topics-ps-current-warning-face
                      :empty-face persp-topics-ps-empty-warning-face)
    (persp-topics-persp-kill)))

(defun persp-topics-select-template-and-spawn ()
  "Select a topic template and spawn it.
Uses the `default-directory' of the current buffer.
This does not do anything with perspectives.
It only spawns the items in the template where ever you are."
  (interactive)
  (message "Spawn a topic template.")
  (grid-select  :items (persp-topics-quick-template-names)
                :action 'persp-topics-spawn-template-in-dir
                :column-width persp-topics-ts-column-width
                :auto-select persp-topics-auto-select
                :grid-face persp-topics-ts-grid-face
                :current-face persp-topics-ts-current-face
                :empty-face persp-topics-ts-empty-face))

;;-------------------------------------------------------------------
;; Template helper functions.
;;-------------------------------------------------------------------

(defun persp-topics-gnu-splash ()
  "Determine which gnu splash screen to display and display it.
Uses `normal-splash-screen' for non gui Emacs and `fancy-startup-screen'
otherwise."
  (if (not (get-buffer "*GNU Emacs*"))
      (if (use-fancy-splash-screens-p)
      	  (fancy-startup-screen)
        (normal-splash-screen t))))

(defun persp-topics-find-readme (&optional convert wrap-preserve)
  "Try to find a readme file.
if CONVERT and the file is markdown, and pandoc is installed,
convert to org and load that instead.
If WRAP-PRESERVE is t then do so.

This requires `pandoc' to be installed on your system."
  (interactive)
  (let* ((is-md (f-file? "README.md"))
         (is-org (f-file? "README.org"))
         (convert-it (and is-md convert (not is-org))))

    (if convert-it
        (persp-topics-find-file-md-as-org "README.md" wrap-preserve)
      (if is-org
          (find-file "README.org")
        (find-file "README.md")))))

(defun persp-topics-find-readme-org (&optional wrap-preserve)
  "A find readme that always loads readme files as org.
If CONVERT and the file is markdown, and pandoc is installed,
convert to org and load that instead.
If WRAP-PRESERVE is t then do so."
  (interactive)
  (persp-topics-find-readme t wrap-preserve))

(defun persp-topics-find-el ()
  "Find an el file in the current directory.
The goal is to open the el for the package being visited.

It retrieves a list of .el files, then filters them by
matches on the base name of the directory. If it finds
matches, the first one is used. Otherwise it uses the
first .el file from the directory listing."
  (let* ((el-files (directory-files "." nil "\\.*\\.el$"))
         (_ (message "el-files %s" el-files ))
         (base-name (downcase (file-name-base (expand-file-name "."))))
         (_ (message "base-name %s" base-name ))
         (matches (seq-filter
                   (lambda (fname) (string-match base-name fname))
                   el-files)))
    (message "matches %s" matches )
    (when el-files
      (find-file (if (and matches (< 0 (length matches)))
                     (car matches)
                   (car el-files))))))

(defun persp-topics-jump-to-register(register &optional delete)
  "The same as REGISTER's `jump-to-register' but switches perspectives.
If the marker is in a buffer in another perspective, instead of bringing
the buffer to the current perspective go to the other perspective to
visit the mark. DELETE indicates to delete the register."

  (interactive (list (register-read-with-preview
                      "Jump to register: "
                      #'register--jumpable-p)
                     current-prefix-arg))

  (let* ((val (get-register register))
         (buffer (marker-buffer val))
         (persp (cdr (persp-buffer-in-other-p buffer))))

    (when persp (persp-switch persp))
    (register-val-jump-to val delete)))

(defun persp-topics-ielm (&optional name)
  "Open an ielm session in the current perspective.
Will tell ielm to use a NAME after the perspective unless another NAME
is given.

NOTE: This has turned out to be a bad idea on it's own. The function
`eir-eval-in-repl-lisp' sends any Lisp code only to ielm and
perspectives seem to think all ielm buffers belong in all perspectives.
The opposite of what was desired. It would require at least replacing
the ielm layer on top of `eir'. I'm not sure it's worth it. Leaving for
now."
  (interactive)
  (let ((name (or name
                  (format "*ielm*<%s>" (persp-current-name)))))
    (ielm name)))

(defun persp-topics-eshell ()
  "Create a shell use the current persp number in it's name.
If the shell buffer exists a new number will be found in increments of
100."
  (interactive)
  (let ((persp-num (persp-topics-persp-num))
        (num
         (car (seq-filter
               (lambda (num) (not (get-buffer (format "*eshell*<%s>" num))))
               (persp-topics-range num 1000 100))))))
  (eshell num))

(defun persp-topics-shell ()
  "Create a shell use the current persp name in it's name."
  (interactive)
  (let ((name (or name
                  (format "*shell*<%s>" (persp-current-name)))))
    (shell name)))

;; Helpers for the helpers.

(defun persp-topics-range (start stop &optional increment)
  "Give a list of numbers in range from START to STOP by INCREMENT.
The default is to increment by 1."
  (let* ((increment (or increment  1))
         (increment (if (eq increment 0) 1 increment))
         (new-start (+ increment start))
         (continue (cond
                    ((> increment 0) (<= new-start stop))
                    ((< increment 0) (>= new-start stop))
                    (t nil))))
    (if continue
        (append (list start)
                (grid-select-range new-start stop increment))
      (list start))))

(defun persp-topics-current-persp-num ()
  "Return the current perspective number."
  (let* ((name (persp-current-name))
         (names (persp-names))
         (count (1- (length names))))

    (car (seq-filter (lambda (num) (equal name (nth num names)))
                     (persp-topics-range 0 count)))))

;;-------------------------------------------------------------------
;; Markdown conversion functions.
;;-------------------------------------------------------------------

(defun persp-topics-make-pandoc-cmd (wrap-preserve)
  "Create the pandoc command for markdown with WRAP-PRESERVE or not."
  (let ((wrap-preserve (if wrap-preserve "--wrap=preserve" "")))
    (format "pandoc -f markdown -t org %s" wrap-preserve)))

(defun persp-topics-md-region->org (start end &optional wrap-preserve output-buffer)
  "Convert region from markdown to org.
Using the region interface from START to END.
Adds WRAP-PRESERVE if set. Directs to OUTPUT-BUFFER if given."
  (interactive "r")
  (let* ((pandoc (persp-topics-make-pandoc-cmd  wrap-preserve))
         (output-buffer (or output-buffer t)))
    (shell-command-on-region start end pandoc output-buffer t)))

(defun persp-topics-md-buffer->org (&optional buffer wrap-preserve)
  "Convert a markdown BUFFER to a new org buffer.
If WRAP-PRESERVE is set changes the pandoc command accordingly.
Defaults to converting the current buffer. Creates a new buffer with the
same name, but with an .org extension."
  (interactive)
  (let* ((buffer (or buffer (current-buffer)))
         (name (buffer-name buffer))
         (extension (file-name-extension name))
         (base-name (file-name-base name))
         (new-name (format "%s.org" base-name)))

    (if (equal extension "md")
        (progn
          (persp-topics-shell-command-on-buffer
           buffer
           (persp-topics-make-pandoc-cmd wrap-preserve) new-name)
          (pop-to-buffer new-name)
          (org-mode))
      (message "Persp-Topics: md->org, Can only convert markdown buffers."))))

(defun persp-topics-shell-command-on-buffer (buffer command &optional output-buffer)
  "Run shell COMMAND on contents of BUFFER, direct output to OUTPUT-BUFFER."
  (interactive)
  (with-current-buffer buffer
    (shell-command-on-region (point-min) (point-max)
                             command
                             output-buffer)))

(defun persp-topics-find-file-md-as-org (filename &optional wrap-preserve)
  "Find a markdown file with FILENAME, convert and load it as an org file.
If WRAP-PRESERVE is true then do that.
If called interactively prompts for a file name.
If file is not markdown the file is simply loaded.
If the file is markdown but pandoc is not available then
the file is loaded as markdown."

  (interactive
   (list
    (read-file-name "File name:")))

  (let ((pandoc (executable-find "pandoc"))
        (markdown (equal (file-name-extension filename) "md")))

    (if (not markdown)
        (find-file filename)

      (if (not pandoc)
          (progn
            (message "Persp-Topics: Unable to convert %s without pandoc." filename)
            (find-file filename))

        (let* ((buffer-name (format "%s.org" (file-name-base filename)) )
               (cmd-format (concat (persp-topics-make-pandoc-cmd wrap-preserve) " %s"))
               (pandoc (format cmd-format filename)))
          (with-current-buffer (get-buffer-create buffer-name )
            (pop-to-buffer buffer-name)
            (shell-command pandoc buffer-name)
            (org-mode)))))))

(defun persp-topics-md->org (md-file org-file &optional wrap-lines)
  "Convert MD-FILE to ORG-FILE.
If WRAP-LINES is t then do so.

This requires `pandoc' to be installed on your system."
  (interactive
   (list
    (read-file-name "Markdown file name:")
    (read-file-name "Org file name:")))

  (let* ((pandoc (executable-find "pandoc"))
         (arg-format "pandoc -f markdown -t org %s -o %s %s")
         (wrap-lines (if wrap-lines
                         "--wrap=preserve"
                       ""))
         (is-md (f-file? md-file))
         (convert-it (and pandoc is-md)))

    (cond ((not is-md)
           (message
            "Persp-topics: md->org, file does not exist: %s" md-file))
          ((not pandoc)
           (message
            "Persp-topics: md->org, Cannot convert %s, pandoc not found."
            md-file)))

    (if convert-it
        (shell-command
         (format arg-format wrap-lines org-file md-file)))))

;;-----------------------------------------------------------
;; Template and Quick functions.
;;-----------------------------------------------------------

(defun persp-topics-make-default-topic (name dir template-name)
  "Create a generic topic for temporary use.
Use the given NAME and DIR and TEMPLATE-NAME to create a perspective."
  (list (cons :name name)
        (cons :dir dir)
        (cons :spawn-template template-name)))

(defun persp-topics-select-quick-template ()
  "Give a selection of spawn templates to choose from."
  (grid-select :items        (persp-topics-quick-template-names)
               :column-width persp-topics-ts-column-width
               :auto-select  persp-topics-auto-select
               :grid-face    persp-topics-ts-grid-face
               :current-face persp-topics-ts-current-face
               :empty-face   persp-topics-ts-empty-face))

(defun persp-topics-quick-template-names ()
  "Give a list of the spawn templates disignated as quick."
  (map-values (map-keys (persp-topics-quick-templates))))

(defun persp-topics-template-names ()
  "Give a list of all the template names."
  (map-values (map-keys persp-topics-spawn-templates)))

(defun persp-topics-quick-templates ()
  "Give a list of quick the templates."
  (persp-topics-filter persp-topics-spawn-templates :quick t))

(defun persp-topics-get-spawn-template (name)
  "Find the spawn template by NAME."
  (thread-last persp-topics-spawn-templates
               (mapcar (apply-partially #'persp-topics-find-template
                                        :name name))
               (delete nil)
               car
               (alist-get :spawn)))

(defun persp-topics-spawn-template-no-persp (template-name &optional dir)
  "Spawn a topic with TEMPLATE-NAME in DIR.

Prompts for a template name if used interactively.

Does not create a perspective. This can be used
for the initial opening display in Emacs for instance.

If DIR is not provided or defined in the topic,
the `default-directory' is used."
  (interactive
   (list
    (completing-read "Template: " (persp-topics-template-names))
    (read-directory-name "Directory: " default-directory)))

  (let ((spawn-list (persp-topics-get-spawn-template template-name)))

    (if (not spawn-list)
        (message "Persp-topics-spawn-topic-no-persp; Spawn template Name: %s not found."
                 template-name)

      (let ((dir (or dir
                     default-directory)))

        ;; change the default directory for current buffer The current
        ;; buffer should be this perspective's Scratch buffer.
        (cd dir)
        ;; spawn the things.
        (persp-topics-spawn-in-dir spawn-list dir)))))

;;-----------------------------------------------------------
;; Helpers
;;-----------------------------------------------------------

(defun persp-topics-match-dir-v-fn (value)
  "Create a lambda function for comparison of an alist's :dir VALUE."
  (lambda (x)
    (if (equal (expand-file-name (alist-get :dir x))
               value)
        x nil)))

(defun persp-topics-match-kv-fn (key value)
  "Create a lambda function for comparison of an alist's KEY, VALUE."
  (lambda (x)
    (if (equal (alist-get key x)
               value)
        x nil)))

(defun persp-topics-find (key value)
  "Find the first topic which has a matching KEY, VALUE pair."
  (let ((comp-fn (if (eq key :dir)
                     (persp-topics-match-dir-v-fn value)
                   (persp-topics-match-kv-fn key value))))

    (thread-last (mapcar comp-fn persp-topics)
                 (delete nil)
                 car)))

(defun persp-topics-find-template (keyword value an-alist)
  "Check for KEYWORD VALUE in AN-ALIST, return AN-ALIST if found."
  (if (equal (alist-get keyword an-alist) value)
      an-alist
    nil))

(defun persp-topics-filter (items key value)
  "Give a list alist ITEMS filtered by KEY and VALUE."
  (delete nil
          (mapcar (apply-partially #'persp-topics-find-template key value)
                  items)))

(defun persp-topics-names (topics)
  "Given a list of TOPICS return a list of their names."
  (mapcar (lambda (x) (alist-get :name x))
          topics))

(defun persp-topics-in-group (group)
  "Filter `persp-topics' by GROUP."
  (persp-topics-filter persp-topics :group group))

(defun persp-topics-names-in-group (group)
  "Provide a list of topic names in GROUP."
  (persp-topics-names (persp-topics-in-group group)))

(defun persp-topics-group-names ()
  "Give a list of topic group names."
  (thread-last persp-topics
               (mapcar (lambda (x) (alist-get :group x)))
               seq-uniq
               (delete nil)))

(defun persp-topics-inactive-or-all (topic-names &optional all)
  "Return a list inctive TOPIC-NAMES.
If ALL is true return all TOPIC-NAMES given."
  (if (or all
          (not persp-topics-show-only-inactive))
      topic-names
    (seq-difference
     topic-names
     (persp-names))))

;;-----------------------------------------------------------
;; Going there.
;;-----------------------------------------------------------

(defun persp-topics-goto-named (topic-name)
  "Go to a topic with TOPIC-NAME."
  (persp-topics-goto (persp-topics-find :name topic-name)))

(defun persp-topics-is-name-a-persp (name)
  "Determine if a perspective with this NAME exists."
  (gethash name (perspectives-hash)))

(defun persp-topics-goto (topic)
  "Switch to, or create the perspective of the TOPIC name given."
  (let-alist topic
    (if (persp-topics-is-name-a-persp .:name)
        (persp-switch .:name)
      (persp-topics-spawn-topic topic))))

(defun persp-topics-spawn-topic (topic)
  "Create a new perspective from the TOPIC definition.
spawn all functions in dir, using the perspective's scratch buffer
as the parent buffer to all.
Splits the frame and spawns the functions according to the
spawn entries in the TOPIC."
  (let-alist topic
    (persp-switch .:name)
    (let ((dir (or .:dir
                   (read-directory-name "Default Directory:")))
          (spawn-list (or .:spawn
                          (persp-topics-get-spawn-template .:spawn-template))))

      ;; change the default directory for current buffer The current
      ;; buffer should be this perspective's Scratch buffer.
      (cd dir)
      ;; spawn the things.
      (persp-topics-spawn-in-dir spawn-list dir)
      (persp-add-buffer "*Messages*")
      (run-hooks 'persp-topics-post-create-hook))))

(defun persp-topics-spawn-in-dir (spawn-list dir)
  "Open spawn items in SPAWN-LIST with DIR according to their settings.
Set the `default-directory' and create a unique buffer name after the directory name.
Spawn all entries with that new buffer and directory.
correct path."
  (let* ((default-directory dir)
         (buffer-name
          (generate-new-buffer-name
           (format "*%s*" (file-name-base dir))))
         (buffer (get-buffer-create buffer-name)))

    (with-current-buffer buffer
      (cd dir)
      (persp-topics-spawn spawn-list))))

(defun persp-topics-spawn (spawn-list)
  "Spawn the SPAWN-LIST entries."
  (mapcar #'persp-topics-spawn-entry spawn-list))

(defun persp-topics-spawn-entry (spawn-entry)
  "Spawn an entry and split the window and move as asked.
Using the values of SPAWN-ENTRY.

If defined, calls a prefix-fn, split-fn and move-fn in that order. These
could obviously be abused. The intention is to use split-fn for
split-window-???? functions, and the move-fn for windmove-????
functions. The prefix can be what you want, and you can of course just
write your own function to do whatever. I can't imagine what to use the
prefix-fn for. But perhaps that will come.

Do what you like the intention for their use is defined.

Finally, based on the the values of :fn and :shell call the function
with args or execute an async-shell command with args."

  (let-alist spawn-entry
    (when .:prefix-fn (funcall .:prefix-fn))
    (when .:split-fn (funcall .:split-fn))
    (when .:move-fn (funcall .:move-fn))

    (cond
     (.:fn
      (if .:args
          (apply .:fn (if (stringp .:args)
                          (string-split .:args)
                        (list .:args)))
        (funcall .:fn)))
     (.:shell
      (async-shell-command (format "%s %s" .:shell .:args))))

    (when .:spawn-template
      (persp-topics-spawn (persp-topics-get-spawn-template .:spawn-template)))))

(defun persp-topics-list-names ()
  "List the names of all the topics."
  (map-values (map-keys persp-topics)))

(provide 'persp-topics)
;;; persp-topics.el ends here
