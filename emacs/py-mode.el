;; py-mode.el
;; Originally written by patrykmodz (2026)
;; Assisted by ChatGPT-6
;; Inspired by simpc-mode

;; MIT LICENSE
;; Copyright 2026 patrykmodz <contact.patrykmodz@gmail.com>
;;
;; Permission is hereby granted, free of charge, to any person obtaining
;; a copy of this software and associated documentation files (the
;; "Software"), to deal in the Software without restriction, including
;; without limitation the rights to use, copy, modify, merge, publish,
;; distribute, sublicense, and/or sell copies of the Software, and to
;; permit persons to whom the Software is furnished to do so, subject to
;; the following conditions:
;;
;; The above copyright notice and this permission notice shall be
;; included in all copies or substantial portions of the Software.
;;
;; THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
;; EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
;; MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
;; NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE
;; LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN
;; ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
;; CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
;; SOFTWARE.

(require 'subr-x)

(defvar py-mode-syntax-table
  (let ((table (make-syntax-table)))
    ;; Python comments
    (modify-syntax-entry ?# "<" table)
    (modify-syntax-entry ?\n ">" table)

    ;; Strings
    (modify-syntax-entry ?' "\"" table)
    (modify-syntax-entry ?\" "\"" table)

    table))

(defun py-mode-keywords ()
  '("False" "None" "True"
    "and" "as" "assert" "async" "await"
    "break" "class" "continue" "def" "del"
    "elif" "else" "except" "finally"
    "for" "from" "global" "if" "import"
    "in" "is" "lambda" "nonlocal" "not"
    "or" "pass" "raise" "return" "try"
    "while" "with" "yield"))

(defun py-mode-builtins ()
  '("abs" "all" "any" "ascii" "bin" "bool"
    "breakpoint" "bytearray" "bytes" "callable"
    "chr" "classmethod" "compile" "complex"
    "delattr" "dict" "dir" "divmod" "enumerate"
    "eval" "filter" "float" "format" "frozenset"
    "getattr" "globals" "hasattr" "hash" "help"
    "hex" "id" "input" "int" "isinstance"
    "issubclass" "iter" "len" "list" "locals"
    "map" "max" "memoryview" "min" "next"
    "object" "oct" "open" "ord" "pow" "print"
    "property" "range" "repr" "reversed" "round"
    "set" "setattr" "slice" "sorted" "staticmethod"
    "str" "sum" "super" "tuple" "type" "vars"
    "zip" "__import__"))

(defun py-mode-font-lock-keywords ()
  (list
   ;; Function definitions
   '("\\_<def\\_>\\s-+\\([a-zA-Z_][a-zA-Z0-9_]*\\)"
     (1 font-lock-function-name-face))

   ;; Class definitions
   '("\\_<class\\_>\\s-+\\([a-zA-Z_][a-zA-Z0-9_]*\\)"
     (1 font-lock-type-face))

   ;; Decorators
   '("^\\s-*\\(@[a-zA-Z_][a-zA-Z0-9_.]*\\)"
     (1 font-lock-preprocessor-face))

   ;; Keywords
   `(,(regexp-opt (py-mode-keywords) 'symbols)
     . font-lock-keyword-face)

   ;; Built-in functions and types
   `(,(regexp-opt (py-mode-builtins) 'symbols)
     . font-lock-builtin-face)))

(defun py-mode--previous-non-empty-line ()
  "Return the previous non-empty line and its indentation."
  (save-excursion
    (beginning-of-line)
    (if (bobp)
        nil
      (forward-line -1)
      (while (and (not (bobp))
                  (string-empty-p
                   (string-trim
                    (thing-at-point 'line t))))
        (forward-line -1))

      (unless (string-empty-p
               (string-trim
                (thing-at-point 'line t)))
        (cons (string-trim-right
               (thing-at-point 'line t))
              (current-indentation))))))

(defun py-mode--desired-indentation ()
  "Calculate indentation for the current line."
  (let ((prev (py-mode--previous-non-empty-line)))
    (if (not prev)
        0
      (let* ((indent-len 4)
             (prev-line (car prev))
             (prev-indent (cdr prev))
             (cur-line (string-trim-left
                        (thing-at-point 'line t))))
        (cond
         ;; Dedent before these keywords
         ((string-match-p
           "^\\(elif\\|else\\|except\\|finally\\)\\_>"
           cur-line)
          (max (- prev-indent indent-len) 0))

         ;; Increase indentation after a colon
         ((string-suffix-p ":" prev-line)
          (+ prev-indent indent-len))

         ;; Otherwise retain previous indentation
         (t prev-indent))))))

(defun py-mode-indent-line ()
  "Indent the current line."
  (interactive)
  (let* ((desired (py-mode--desired-indentation))
         (offset (max (- (current-column)
                         (current-indentation))
                      0)))
    (indent-line-to desired)
    (when (> offset 0)
      (move-to-column (+ desired offset)))))

(defun py-mode-syntax-propertize (start end)
  "Handle Python triple-quoted strings between START and END."
  (goto-char start)
  (while (re-search-forward "\\(\"\"\"\\|'''\\)" end t)
    (let ((pos (match-beginning 0)))
      ;; Mark the first quote as a generic string delimiter.
      (put-text-property pos (1+ pos)
                         'syntax-table (string-to-syntax "|"))
      ;; The remaining two quotes are punctuation.
      (put-text-property (1+ pos) (+ pos 3)
                         'syntax-table (string-to-syntax ".")))))

(define-derived-mode py-mode prog-mode "Simple Python"
  "Simple major mode for editing Python files."
  :syntax-table py-mode-syntax-table

  (setq-local font-lock-defaults
              '(py-mode-font-lock-keywords))

  (setq-local indent-line-function
              'py-mode-indent-line)

  (setq-local comment-start "# ")
  (setq-local comment-end "")

  (setq-local indent-tabs-mode nil)
  (setq-local tab-width 4)

  (setq-local syntax-propertize-function
              'py-mode-syntax-propertize))

(provide 'py-mode)
