;; simpc-mode.el
;; Originally written by Alexey Kutepov <reximkut@gmail.com> (2020)
;; Modified by patrykmodz <contact@patrykmodz@gmail.com> (2026)
;; Source: https://github.com/rexim/simpc-mode

;; MIT LICENSE
;; Copyright 2020 Alexey Kutepov <reximkut@gmail.com>
;;
;; Permission is hereby granted, free of charge, to any person obtaining
;; a copy of this software and associated documentation files (the
;; "Software"), to deal in the Software without restriction, including
;; without limitation the rights to use, copy, modify, merge, publish,
;; distribute, sublicense, and/or sell copies of the Software, and to
;; permit persons to whom the Software is furnished to do so, subject
;; to the following conditions:
;;
;; The above copyright notice and this permission notice shall be
;; included in all copies or substantial portions of the Software.
;;
;; THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
;; EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
;; MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
;; NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS
;; BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN
;; ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
;; CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
;; SOFTWARE.

(require 'subr-x)

(defgroup simpc nil
  "Simple C and C++ major mode."
  :group 'languages)

(defcustom simpc-indent-offset 4
  "Number of spaces used for each indentation level."
  :type 'integer
  :group 'simpc)

(defvar simpc-mode-syntax-table
  (let ((table (make-syntax-table)))
    (modify-syntax-entry ?/ ". 124b" table)
    (modify-syntax-entry ?* ". 23" table)
    (modify-syntax-entry ?\n "> b" table)
    (modify-syntax-entry ?# "." table)
    (modify-syntax-entry ?' "\"" table)
    (modify-syntax-entry ?< "." table)
    (modify-syntax-entry ?> "." table)
    (modify-syntax-entry ?& "." table)
    (modify-syntax-entry ?% "." table)
    table)
  "Syntax table used by `simpc-mode'.")

(defun simpc-types ()
  '("char" "int" "long" "short" "void" "bool" "float" "double"
    "signed" "unsigned" "char16_t" "char32_t" "char8_t"
    "int8_t" "uint8_t" "int16_t" "uint16_t" "int32_t"
    "uint32_t" "int64_t" "uint64_t" "uintptr_t"
    "size_t" "ptrdiff_t" "va_list"))

(defun simpc-keywords ()
  '("auto" "break" "case" "const" "continue" "default" "do"
    "else" "enum" "extern" "for" "goto" "if" "register"
    "return" "sizeof" "static" "struct" "switch" "typedef"
    "union" "volatile" "while" "alignas" "alignof" "and"
    "and_eq" "asm" "atomic_cancel" "atomic_commit"
    "atomic_noexcept" "bitand" "bitor" "catch" "class"
    "co_await" "co_return" "co_yield" "compl" "concept"
    "const_cast" "consteval" "constexpr" "constinit"
    "decltype" "delete" "dynamic_cast" "explicit" "export"
    "false" "friend" "inline" "mutable" "namespace" "new"
    "noexcept" "not" "not_eq" "nullptr" "operator" "or"
    "or_eq" "private" "protected" "public" "reflexpr"
    "reinterpret_cast" "requires" "static_assert" "static_cast"
    "synchronized" "template" "this" "thread_local" "throw"
    "true" "try" "typeid" "typename" "using" "virtual"
    "wchar_t" "xor" "xor_eq"))

(defun simpc-font-lock-keywords ()
  (list
   '("# *\\(warn\\|error\\)" . font-lock-warning-face)
   '("# *[#a-zA-Z0-9_]+" . font-lock-preprocessor-face)
   '("# *include\\(?:_next\\)?\\s-+\\(\\(<\\|\"\\).*\\(>\\|\"\\)\\)"
     (1 font-lock-string-face))
   '("\\(?:enum\\|struct\\)\\s-+\\([a-zA-Z0-9_]+\\)"
     (1 font-lock-type-face))
   `(,(regexp-opt (simpc-keywords) 'symbols)
     . font-lock-keyword-face)
   `(,(regexp-opt (simpc-types) 'symbols)
     . font-lock-type-face)))

(defun simpc--line ()
  "Return the current line without leading or trailing whitespace."
  (string-trim
   (buffer-substring-no-properties
    (line-beginning-position)
    (line-end-position))))

(defun simpc--code-position-p (position)
  "Return non-nil if POSITION is not inside a comment or string."
  (let ((state (syntax-ppss position)))
    (not (or (nth 3 state)
             (nth 4 state)))))

(defun simpc--previous-code-delimiter (position)
  "Find the previous structural delimiter before POSITION."
  (save-excursion
    (goto-char position)
    (let ((found nil))
      (while (and (not found)
                  (re-search-backward "[;{}]" nil t))
        (when (simpc--code-position-p (1+ (point)))
          (setq found (point))))
      found)))

(defun simpc--brace-kind (open-pos)
  "Return the kind of construct opened at OPEN-POS."
  (let* ((delimiter (simpc--previous-code-delimiter open-pos))
         (start (if delimiter (1+ delimiter) (point-min)))
         (header (buffer-substring-no-properties start open-pos)))
    (cond
     ;; Switch must be an actual control statement, not part of a name.
     ((string-match-p
       "\\_<switch\\_>[ \t\n]*("
       header)
      'switch)

     ((string-match-p "\\_<enum\\_>" header)
      'enum)

     ((string-match-p "\\_<class\\_>" header)
      'class)

     ((string-match-p "\\_<struct\\_>" header)
      'struct)

     (t 'block))))

(defun simpc--opening-indent (position)
  "Return the indentation of the line containing POSITION."
  (save-excursion
    (goto-char position)
    (current-indentation)))

(defun simpc--switch-label-p (line)
  "Return non-nil when LINE is a switch label."
  (string-match-p
   "\\`\\(?:case\\_>.*:\\|default\\s-*:\\)"
   line))

(defun simpc--access-specifier-p (line)
  "Return non-nil when LINE is a class access specifier."
  (string-match-p
   "\\`\\(?:public\\|private\\|protected\\)[ \t]*:"
   line))


(defun simpc--label-p (line)
  "Return non-nil when LINE is a C or C++ label."
  (and (string-match-p
        "\\`[[:word:]_]+[ \t]*:\\(?:[^:]\\|$\\)"
        line)
       (not (simpc--switch-label-p line))
       (not (simpc--access-specifier-p line))))



(defun simpc--label-before-p (open-pos line-start)
  "Return non-nil when a label occurs before LINE-START in this block."
  (save-excursion
    (goto-char line-start)
    (let ((found nil))
      (while (and (not found)
                  (re-search-backward
                   "^[ \t]*[[:word:]_]+[ \t]*:\\(?:[^:]\\|$\\)"
                   open-pos t))
        (when (simpc--code-position-p (point))
          (setq found t)))
      found)))


(defun simpc--desired-indentation ()
  "Calculate indentation from the current syntactic context."
  (let* ((offset simpc-indent-offset)
         (line (simpc--line))
         (line-start (line-beginning-position))
         (state (syntax-ppss line-start))
         (open-pos (nth 1 state))
         (open-char (and open-pos (char-after open-pos)))
         (kind (and open-pos
                    (eq open-char ?{)
                    (simpc--brace-kind open-pos)))
         (base (if open-pos
                   (simpc--opening-indent open-pos)
                 0)))

    (cond
     ;; Closing parentheses align with their opening parenthesis.
     ((and open-pos
           (eq open-char ?\()
           (string-prefix-p ")" line))
      (simpc--opening-indent open-pos))

     ;; Arguments inside multiline parentheses.
     ((and open-pos
           (eq open-char ?\())
      (+ (simpc--opening-indent open-pos) offset))

     ;; Closing braces align with their opening brace.
     ((and open-pos
           (eq open-char ?{)
           (string-prefix-p "}" line))
      base)

     ;; Access specifiers align one level inside the class.
     ((and (eq kind 'class)
           (simpc--access-specifier-p line))
      (+ base offset))

     ;; Class members are two levels inside the class.
     ((eq kind 'class)
      (+ base (* offset 2)))

     ;; Enum members are one level inside the enum.
     ((eq kind 'enum)
      (+ base offset))

     ;; Struct members are one level inside the struct.
     ((eq kind 'struct)
      (+ base offset))

     ;; Switch labels are one level inside the switch.
     ((and (eq kind 'switch)
           (simpc--switch-label-p line))
      (+ base offset))

     ;; Statements inside switch cases are two levels inside.
     ((eq kind 'switch)
      (+ base (* offset 2)))

     ;; Labels inside ordinary blocks.
     ((and (eq kind 'block)
           (simpc--label-p line))
      (+ base offset))

     ;; Statements following labels.
     ((and (eq kind 'block)
           (simpc--label-before-p open-pos line-start))
      (+ base (* offset 2)))

     ;; Ordinary block contents.
     ((eq kind 'block)
      (+ base offset))

     ;; Top-level code.
     (t 0))))

(defun simpc-indent-line ()
  "Indent the current line."
  (interactive)
  (let ((column (- (current-column) (current-indentation)))
        (indent (max 0 (simpc--desired-indentation))))
    (indent-line-to indent)
    (when (> column 0)
      (move-to-column (+ indent column)))))

(defun simpc-indent-region ()
  "Indent the active region."
  (interactive)
  (let ((start (if (use-region-p)
                   (region-beginning)
                 (point-min)))
        (end (if (use-region-p)
                 (region-end)
               (point-max))))
    (save-excursion
      (goto-char start)
      (beginning-of-line)
      (while (< (point) end)
        (unless (looking-at-p "[ \t]*$")
          (simpc-indent-line))
        (forward-line 1)))))

(define-derived-mode simpc-mode prog-mode "Simple C"
  "Simple major mode for editing C and C++."
  :syntax-table simpc-mode-syntax-table
  (setq-local font-lock-defaults '(simpc-font-lock-keywords))
  (setq-local indent-line-function #'simpc-indent-line)
  (setq-local comment-start "// ")
  (setq-local comment-end "")
  (setq-local indent-tabs-mode nil))

(provide 'simpc-mode)
