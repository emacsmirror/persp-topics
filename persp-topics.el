;;; persp-topics.el --- Create and use perspective topics.  -*- lexical-binding:t -*-

;; Author: Erica Lina Qi (Zenie) <EricaLinaQi@posteo.com>
;; Copyright (C) 2025 Erica Lina Qi <EricaLinaQi@posteo.com>
;;
;; Package-Requires: ((emacs "29.1") (perspective "2.20"))
;; Keywords: convenience
;; URL: https://codeberg.org/ZeniesQis/persp-topics.git.el
;; Version: 0.1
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
;;;
;;; This code was inspired by Xmonad topics. A topic there is a desktop
;;; definiton. It has a name, a working directory and a list of things
;;; that should be run there. The first time you go to that desktop
;;; everything magically starts up. From then on, you get there the same
;;; way, but if the desktop is not empty, nothing new happens.
;;;
;;; Persp-Topics are similar. They don't exist until you ask for them,
;;; and when you do they start-up and configure themselves as you've
;;; defined them. As long as the persp is alive it will just go back to
;;; it. If you kill the persp then it will be recreated the next time
;;; you ask for it.
;;; 
;;; This automates the creation of perpsectives a little bit. I had a few
;;; generic functions I would use, but there was a litter of variants.
;;; This replaces the need to create new functions, and makes them easier
;;; to manage.
;;;
;;; Each topic has a name, path and list of spawn items. A spawn item is
;;; a function or shell command, arguments, as well as 3 additional
;;; functions. A prefix function, a split function and a move function
;;; which occur in that order before the actual function is called with
;;; any arguments it is given.
;;;
;;; There is also a list of spawn-templates which can be shared by
;;; topics. Instead of specifying :spawn items within each topic
;;; definition, specify a :spawn-template name. (:spawn-template . <name of
;;; template>)  A spawn template is as simple as a the spawn section of
;;; a topic with a name.
;;;
;;; The spawn templates enable another feature, Quick Topics. A Quick
;;; Topic is generated without a definition, on the spot. It only needs a
;;; name, a directory, and a Spawn template chocie. This makes it easy
;;; to create a perspective on the random thing you just cloned, or some
;;; birectory that you haven't gotten around to adding to your topics
;;; list.
;;;
;;;;;; This is a really simple tool. It could be combined with fancier things.
;;; I like that it is simple. There is nothing to manage
;;; other than the topic entries, and they do all I need so I don't need
;;; to write code for each new topic I dream up. It would be easy to plug
;;; in your own functions to do about anything. Have at it if you like.
;;;
;;; Arguments are not fancy for a shell command it's just a string of
;;; whatever you want. For elisp functions it gets more complicated and
;;; I didn't worry about it. So far all I want them for is to do a
;;; find-file or Dired which is just a single string argument.
;;;
;;; 
;;; There might be a better design for this, but this was easy. I like
;;; the readability of the keywords which make it clear what everything
;;; is supposed to be doing.
;;;
;;; The prefix, split and move functions could easily be misused for
;;; otherthings, and of course you could write your own functions which
;;; do all sorts of things. The idea was just to simplify the
;;; specifications for these things and make it easy to select them.
;;;
;;; If you select one that already exists it will just take you there,
;;; and if it doesn't exist yet then it will create it.
;;;
;;; Choosing a topic is a simple select grid by name.
;;; persp-topics-select-and-go.  This uses another Xmonad inspired Emacs Package
;;; called grid-select.
;;;
;;; Setting the variable persp-topics-select-fn allows you to choose between
;;; persp-topics-grid-selecct and persp-topics-select-list which is
;;; simple a completing-read select list that we are all accustemed to..
;;;
;;; Changing the fonts and column width desired for the topics grid
;;; select can be set to the variables persp-topics-ts-grid-face, persp-topics-ts-current-face,
;;; and persp-topics-ts-empty-face, persp-topics-ts-column-width.
;;;
;;; Changing the fonts and column width desired for the Persp-switch
;;; grid select can be set to the variables persp-topics-ps-grid-face,
;;; persp-topics-ps-current-face, and persp-topics-ps-empty-face, persp-topics-ps-column-width.
;;;
;;; If you have Rrepo installed then there is an additional function for
;;; rrepo that allows rrepo to use Topics. It will try to look up a
;;; topic with the path to the repo's install path. If it finds it,
;;; rrepo will use that Topic. If it doesn't find a matching topic it
;;; uses the Quick Topic, Filling in the name and path with the repo's
;;; install-id and path. It is only necessary to choose a spawn-template.
;;;
;;; Code:

(require 'perspective)
(require 'grid-select)
(require 'map)


(defvar persp-topics nil
  "A list of perspective topics for the use of creating perspectives.")

(defvar persp-topics-spawn-templates nil
  "A list of spawn templates for common window and applications.")

(defvar persp-topics-post-topic-create-hooks nil
  "hooks to run at the end of creating a perspective.")

(defvar persp-topics-select-fn 'persp-topics-grid-select
  "The function used to present choices for Persp-topics.
The default is \='select-grid\='the other choice is \='persp-topics-select-list\='.")

(defvar persp-topics-persp-switch-action-list '((Topics! . persp-topics-select-and-go)
                                    (Quick! . persp-topics-quick-topic)
                                    (Kill! . persp-topics-persp-kill))
  "The action list to append to the persp-topics-persp-switch grid-select.
The Key values here will be shown along with the active perspective names
and will call the functions given if chosen.")

;; Topics grid-select settings
(defvar persp-topics-ts-column-width nil
  "Column width for grid-select. If nil, the grid-select default is used.")

(defvar persp-topics-ts-grid-face 'persp-topics-grid-face3
  "The font for the grid select grid.")

(defvar persp-topics-ts-current-face 'persp-topics-current-face3
  "The font for the current cell in the select grid." )

(defvar persp-topics-ts-empty-face 'persp-topics-empty-face3
  "The font for the empty cells in the select grid.")

;; Persp-Switch grid-select settings
(defvar persp-topics-ps-column-width 18
  "Column width for the persp-switch grid-select. If nil, the grid-select
default is used.")

(defvar persp-topics-ps-grid-face 'persp-topics-grid-face2
  "The font for the grid persp-switchselect grid.")

(defvar persp-topics-ps-current-face 'persp-topics-current-face2
  "The font for the current cell in the persp-switch select grid." )

(defvar persp-topics-ps-empty-face 'persp-topics-empty-face2
  "The font for the empty cells in the persp-switch select grid.")

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Faces
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(defface persp-topics-current-face
  '((((background dark)) (:background "#445566"
                          :foreground "#CCAA99"
                          :weight extra-bold
                          :height 1.4))
    (t                   (:background "goldenrod")))
  "*Face used for cell at current position in Grid-select."
  :group 'persp-topics)

(defface persp-topics-grid-face
  '((default :foreground "blue3")
    (((class color) (min-colors 88) (background light))
     :background "#ddddff"
     :height 1.4)
    (((class color) (min-colors 88) (background dark))
     :background "#332233"
     :foreground "wheat"   ;;"#99BBAA"
     :height 1.4))
  "Face (Larger) used for cell values in Grid-select."
  :group 'persp-topics)

(defface persp-topics-empty-face
  '((t :inherit default :height 1.4))
  "Face (Larger) for the empty cells in Grid-select."
  :group 'persp-topics)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(defface persp-topics-empty-face3
  '((t :inherit default :height 1.4))
  "Face for the the empty cells in Grid-select."
  :group 'select-grid)

(defface persp-topics-current-face3
  '((((background dark)) (:background "#999932327777"
                          :foreground "#77EEEE"
                          :weight extra-bold
                          :height 1.4)) ; ~ burgundy / dark magenta
    (t                   (:background "MediumAquamarine")))
  "*Face (Larger) used for cell at current position in Grid-select."
  :group 'select-grid)

(defface persp-topics-grid-face3
  '((default :foreground "blue3")
    (((class color) (min-colors 88) (background light))
     :background "#ddddff"
     :height 1.4)
    (((class color) (min-colors 88) (background dark))
     :background "#222244"
     :foreground "#99BBCC"
     :height 1.4))
  "Face (Larger) used for cell values in Grid-select."
  :group 'select-grid)


;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(defface persp-topics-current-face2
  '((((background dark)) (:background "#555532325555"
                          :foreground "MediumAquamarine"
                          :weight extra-bold
                          :height 1.4))
    (t                   (:background "MediumAquamarine")))
  "*Face used for cell at current position in Grid-select."
  :group 'persp-topics)

(defface persp-topics-grid-face2
  '((default :foreground "blue3")
    (((class color) (min-colors 88) (background light))
     :background "#ddddff"
     :height 1.4)
    (((class color) (min-colors 88) (background dark))
     :background "#331144"
     :foreground "wheat"   ;;"#99BBAA"
     :height 1.4))
  "Face (Larger) used for cell values in Grid-select."
  :group 'persp-topics)

(defface persp-topics-empty-face2
  '((t :inherit default :height 1.4))
  "Face (Larger) for the empty cells in Grid-select."
  :group 'persp-topics)


;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Topic Definitions
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(setq persp-topics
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
                     (:split-fn . split-window-vertically)))))))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Spawn Template Definitions
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(setq persp-topics-spawn-templates
      '(
        ((:name . read-org-dired)
         (:quick . t)
         (:spawn . (((:spawn-template . readme.org))
                    ((:spawn-template . dired-eshell-v)))))
        
        ((:name . read-md-dired)
         (:quick . t)
         (:spawn . (((:spawn-template . readme.md))
                    ((:spawn-template . dired-eshell-v)))))

        ((:name . readme.org)
         (:spawn . (((:fn . find-file)
                     (:args . "README.org")))))

        ((:name . readme.md)
         (:spawn . (((:fn . find-file)
                     (:args . "README.md")))))
        
        ((:name . elisp-dev)
         (:quick . t)
         (:spawn . (((:spawn-template . readme.org))
                    ((:spawn-template . dired-ielm)))))
        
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
         (:spawn . (((:fn . dired)
                     (:args . ".")
                     (:split-fn . split-window-right)
                     (:move-fn . windmove-right))
                    ((:fn . ielm)
                     (:split-fn . split-window-below)
                     (:move-fn . windmove-down)))) )
        
        ;; split the window below with dired above
        ;; and eshell below.
        ((:name . dired-eshell-v)
         (:spawn . (((:fn . dired)
                     (:args . ".")
                     (:split-fn . split-window-right)
                     (:move-fn . windmove-right))
                    ((:fn . eshell)
                     (:split-fn . split-window-below)
                     (:move-fn . windmove-down)))))

        ((:name . dired-magit)
         (:spawn . (((:fn . dired)
                     (:args . "."))
                    ((:fn . magit-status)
                     (:args . ".")
                     (:split-fn . split-window-right)
                     (:move-fn . windmove-right)))))
        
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
        
        ((:name . test)
         ( ((:shell . ls)
            (:args . "-lathp | head")
            (:spawn-template . dired-eshell-v))))))


;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; For Rrepo keeping it here for now
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; if rrepo is installed create this nice function.
;; Assign it to p in Rrepos mode-maps.
(when (require 'rrepo nil 'noerror)

  (defun persp-topics-rrepo-persp-this (&optional install-id)
    "Open a perspective on the current rrepo installation record.
Searches the known persp-topics using the installation path.
If it finds a match it uses that topic. If there is no match
it creates a quick topic using the install-id and path."
    (interactive)
    (let* ((install-id (rrepo-get-id install-id))
           (install-path (rrepo-installation-path install-id))
           (topic (persp-topics-find-dir install-path)))
      (if topic
          (persp-topics-goto topic)
        (persp-topics-quick-topic  install-id install-path)))))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Interactive functions.
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(defun persp-topics-select-and-go (&optional all)
  "Select a topic and go to or create that perspective.
By default only displays inactive topics. Set ALL to true
to see all Topic names."
  (interactive)
  (let* ((names (persp-topics-name-list all))
         (choice (persp-topics-select (append names '(Quick)))))
    (when choice
      (if (eq choice 'Quick)
          (persp-topics-quick-topic)
        (persp-topics-goto (persp-topics-find :name choice))))))

(defun persp-topics-persp-switch+ ()
  "The same as persp-switch but with defineable actions.
By default the actions are Topics, Quick and Kill. This makes it easy to
select a topic and go, create a new quick topic or kill a perspective
you are done with."
  (interactive)
  (grid-select-actions+ (persp-names) 'persp-switch
                        persp-topics-persp-switch-action-list
                        persp-topics-ps-column-width
                        persp-topics-ps-grid-face
                        persp-topics-ps-current-face
                        persp-topics-ps-empty-face))

(defun persp-topics-persp-kill ()
  "A function to select and kill perspectectives."
  (interactive)
  (grid-select-actions+ (persp-names) 'persp-kill nil
                        persp-topics-ps-column-width
                        persp-topics-ps-grid-face
                        persp-topics-ps-current-face
                        persp-topics-ps-empty-face))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Input functions.
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(defun persp-topics-select (items)
  "A central select function for a list of ITEMS.
Uses the function defined in persp-topics-select-fn to prompt for a selection
of an item. Reasonable chocies are, grid-select, and persp-topics-select-list.
The last will give the usual \='completing-read\=' select list."
  (funcall persp-topics-select-fn items))

(defun persp-topics-grid-select (items)
  "Use grid-select for selecting a perspective topic"
  (grid-select items
               persp-topics-ts-column-width
               persp-topics-ts-grid-face
               persp-topics-ts-current-face
               persp-topics-ts-empty-face))

(defun persp-topics-select-list (items)
  "Select a perspective topic from the list of known topics."
  (let ((topic-name (completing-read
                     "Select: "
                     items
                     nil t)))))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Template and Quick functions.
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(defun persp-topics-make-default-topic (name dir template-name)
  "Create a generic topic for temporary use.
Use the given NAME and DIR and TEMPLATE-NAME to create a perspective."
  (list (cons :name name)
        (cons :dir dir)
        (cons :spawn-template template-name)))

(defun persp-topics-select-template ()
  "Give a selection of spawn templates to choose from."
  (persp-topics-select (persp-topics-quick-template-names)))

(defun persp-topics-quick-topic (&optional name dir template)
  "Switch/create Perspective with NAME.
On creation use DIR as the working directory.
TEMPLATE indicates the Spawn template to use.
All parameters will be prompted for if not given."
  (interactive)
  (let ((name (or name (read-no-blanks-input "Perspective Name: ")))
        (dir (or dir (read-directory-name "Default Directory: ")))
        (template (or template
                      (persp-topics-select-template))))
    (when (and name dir template)
      (persp-topics-goto (persp-topics-make-default-topic name dir template)))))
(defun persp-topics-find-template (keyword value an-alist)
  "Check for KEYWORD VALUE in AN-ALIST, return AN-ALIST if found."
  (if (eq (alist-get keyword an-alist) value)
      an-alist
    nil))

(defun persp-topics-quick-template-names ()
  "Give a list of the spawn templates disignated as quick."
  (map-values (map-keys (persp-topics-quick-templates))))

(defun persp-topics-quick-templates ()
  "Give a list of quick the templates."
  (delete nil
          (mapcar (apply-partially 'persp-topics-find-template :quick t)
                  persp-topics-spawn-templates)))

(defun persp-topics-get-spawn-template (name)
  "Find the spawn template by NAME."
  (alist-get :spawn
    (car
     (delete nil
             (mapcar (apply-partially 'persp-topics-find-template :name name)
                     persp-topics-spawn-templates)))))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Helpers
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(defun persp-topics-match-dir-v-fn (value)
  "Create a lambda function for comparison of an alist's :dir VALUE."
  #'(lambda (x)
      (if (equal (expand-file-name (alist-get :dir x))
                 value)
          x nil)))

(defun persp-topics-match-kv-fn (key value)
  "Create a lambda function for comparison of an alist's KEY, VALUE."
  #'(lambda (x)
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

(defun persp-topics-name-list (&optional all)
  "Give a list of the known topic names.
If the the value of ALL is true return all topics, otherwise
return the topics names minus the active perspective names."
  (let* ((topic-names (mapcar #'(lambda (x) (alist-get :name x))
                              persp-topics))
         (inactive-names (seq-difference
                          topic-names
                          (persp-names))))
    (if all
        topic-names
      inactive-names)))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; Going there.
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(defun persp-topics-goto (topic)
  "Switch to, or create the perspective of the TOPIC given.
Otherwise create a new perspective with the topic name in the topic
dir,splitting the frame and spawning the functions according to the
entries in the spawn list or the spawn-template if given."

  (when topic
    (let-alist topic
      (if (gethash .:name (perspectives-hash))
          (persp-switch .:name)

        ;; otherwise create it.
        (progn
          (persp-switch .:name)
          (let ((dir (or .:dir
                         (read-directory-name "Default Directory:")))
                (spawn-list (or .:spawn
                                (persp-topics-get-spawn-template .:spawn-template))))

            ;; change the default directory for current buffer The current
            ;; buffer should be this perspective's Scratch buffer.
            (cd dir)
            ;; spawn the things.
            (persp-topics-spawn spawn-list .:name dir)
            (persp-add-buffer "*Messages*")
            (run-hooks persp-topics-post-topic-create-hooks)))))))

(defun persp-topics-spawn (spawn-list name dir)
  "Open spawn items in SPAWN-LIST with DIR according to their settings.
NAME is used to construct the name of this perspective's scratch buffer
which is automatcally created and use as the method of running all other
functions in what is the perspectives current directory.
\='default-directory\=' is also set to ensure shell commands also run in
correct path."
  (let ((default-directory dir))
    (with-current-buffer (format "*scratch* (%s)" name)
      (mapcar (apply-partially 'persp-topics-spawn-entry name dir)
              spawn-list))))

(defun persp-topics-spawn-entry (name dir spawn-entry)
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
          (funcall .:fn .:args)
        (funcall .:fn)))
     (.:shell
      (async-shell-command (format "%s %s" .:shell .:args))))

    (when .:spawn-template
      (persp-topics-spawn (persp-topics-get-spawn-template .:spawn-template)
              name dir))))

(defun persp-topics-list-names ()
  "List the names of all the topics."
  (map-values (map-keys persp-topics)))

(provide 'persp-topics)
;;; persp-topics.el ends here
