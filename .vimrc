set nocompatible                              " use the newest vim settings

"-----------Plugins----------"
" Managed by vim-plug: :PlugInstall to install, :PlugUpdate to update,
" :PlugClean to remove ones deleted from this list, :PlugUpgrade for vim-plug itself.

" vim-polyglot reads this while loading, so it has to be set first.
" Indent detection is left to vim-sleuth, and polyglot's bundled copy of
" vim-sensible is off so it can't change the settings further down.
let g:polyglot_disabled = ['autoindent', 'sensible']

call plug#begin()

" Files and search
Plug 'preservim/nerdtree'                               " file tree
Plug 'junegunn/fzf', { 'do': { -> fzf#install() } }     " fuzzy finder (downloads its own binary)
Plug 'junegunn/fzf.vim'                                 " :Files, :Buffers, :Rg
Plug 'tpope/vim-eunuch'                                 " :Rename, :Move, :Delete, :SudoWrite

" Git
Plug 'tpope/vim-fugitive'                               " :Git commands
Plug 'tpope/vim-rhubarb'                                " :GBrowse opens the file on GitHub
Plug 'airblade/vim-gitgutter'                           " changed-line markers in the gutter

" Languages
Plug 'vim-polyglot/vim-polyglot'                        " syntax and indent for many languages
Plug 'tpope/vim-sleuth'                                 " detect tabs/spaces and indent width per file

" Editing
Plug 'tpope/vim-commentary'                             " gcc comments a line, gc a selection
Plug 'tpope/vim-repeat'                                 " lets . repeat surround and abolish actions
Plug 'tpope/vim-surround'                               " change surrounding quotes, brackets, tags
Plug 'tpope/vim-abolish'                                " smart substitution and case coercion
Plug 'cohama/lexima.vim'                                " auto-close brackets and quotes
Plug 'godlygeek/tabular'                                " :Tabularize alignment
Plug 'mattn/emmet-vim'                                  " HTML/CSS abbreviation expansion
Plug 'mbbill/undotree'                                  " undo history browser

" Linting
Plug 'dense-analysis/ale'                               " runs whatever linters are installed, asynchronously

" Status line
Plug 'vim-airline/vim-airline'
Plug 'vim-airline/vim-airline-themes'

" PHP
Plug 'arnaud-lb/vim-php-namespace'                      " insert and sort use statements

" Icons in NERDTree and airline (needs a Nerd Font; has to load after them)
Plug 'ryanoasis/vim-devicons'

call plug#end()

" Ships with Vim: makes % jump between if/else/end and HTML tags
silent! packadd! matchit

"-----------Searching----------"
set hlsearch                                            " when there is a previous search pattern, highlight all the matches
set ignorecase                                          " ignore case while searching
set incsearch                                           " show search matches incrementally as you are typing
set suffixes=.bak,~,.o,.h,.info,.swp,.obj,.pyc          " give lower precendence to these file suffixes when searching

"-----------Visuals----------"
set t_Co=256                                            " 256 Color mode in Terminal
" Use the theme's exact colors where the terminal can show them (iTerm2 can,
" Apple's Terminal before macOS 26 cannot and gets the nearest of 256).
if has('termguicolors') && $COLORTERM =~# '^\(truecolor\|24bit\)$'
  let &t_8f = "\<Esc>[38;2;%lu;%lu;%lum"                " needed inside tmux
  let &t_8b = "\<Esc>[48;2;%lu;%lu;%lum"
  set termguicolors
endif
" Let Vim pick the regexp engine per pattern. macOS's /usr/bin/vim defaults to
" the old backtracking one, which stalls on TypeScript's syntax patterns until
" 'redrawtime' runs out and Vim switches highlighting off.
set regexpengine=0
syntax on                                               " turn on syntax highlighting
" The Esper theme that `theme` or `make theme` picked for this machine, or LCARS.
" They are built by scripts/build-vim-colors.js, and set 'background' themselves.
let s:theme = 'lcars'
if filereadable(expand('~/.zsh/p10k-theme'))
  let s:theme = get(readfile(expand('~/.zsh/p10k-theme'), '', 1), 0, s:theme)
endif
if empty(globpath(&runtimepath, 'colors/' . s:theme . '.vim'))
  let s:theme = 'lcars'
endif
execute 'colorscheme' fnameescape(s:theme)
set ruler                                               " show the line and column number of cursor position
set number                                              " show line numbers
set wildmenu                                            " command line completion
set wildmode=list:longest,full                          " display full list of commands
set cursorline                                          " highlight the line the cursor is on
set list                                                " show hidden characters
set listchars=tab:▸\ ,eol:¬                             " show tabs and end of line characters
let g:airline_theme = 'esper'                           " takes its colors from the colorscheme (.vim/autoload/airline/themes/esper.vim)
"let g:airline#extensions#tabline#enabled = 1           " enables powerline to handle tabs
"let g:airline#extensions#tabline#tab_min_count = 2     " only show airline tabline if there is actually a tab
"let g:airline#extensions#tabline#buffer_min_count = 2  "
let g:airline_powerline_fonts = 1                       " turn powerline fonts on
set colorcolumn=80,120                                  " show a column at 80 characters
"highlight OverLength ctermbg=red ctermfg=white guibg=#592929 "highlights everything past 120 characters with light red background
"match OverLength /\%120v.\+/

"let php_sql_query=1                                    " allow for highlighting of MySQL in PHP strings
let php_htmlInStrings=1                                 " allow for highlighting of HTML in PHP strings
"let php_noShortTags=1

"-----------GUI (MacVim)----------"
set guifont=Monaco\ for\ Powerline:h13                  " font for MacVim
set guioptions-=l                                       " remove left scrollbars
set guioptions-=L                                       " remove left scrollbars on a split
set guioptions-=r                                       " remove right scrollbars
set guioptions-=R                                       " remove right scrollbars on a split

"-----------Saving----------"
set updatecount=50                                      " write the swap file to disk after typing 50 chars (default is 200)

"-----------Splits----------"
set splitbelow                                          " create all splits to the bottom
set splitright                                          " create all splits to the right

"-----------Editing----------"
set wrap!                                               " wrap lines to the next line (add ! to prevent wrapping)
set showmatch matchtime=3                               " when adding a bracket or paren, briefly jump to the matching paren for 3/10 of a second
set softtabstop=4                                       " when hitting <BS>, pretend like a tab is removed, even if spaces
set expandtab                                           " expand tabs by default
set shiftwidth=4                                        " number of spaces to use for autoindenting
set shiftround                                          " use multiple of shiftwidth when indenting with '<' and '>'
set tabstop=4                                           " 4 spaces for tab
set smarttab                                            " use smart tabs (http://vimdoc.sourceforge.net/htmldoc/options.html#'smarttab')
set autoindent                                          " copy indent from current line when creating a new line

set ffs=unix,dos,mac                                    " The types of files that can be opened
filetype plugin indent on                               " enables file detection, filetype scripts, and filetype indent scripts

"-----------Mappings----------"

" Toogle NERDTree visibility
map <F2> :NERDTreeToggle<CR>

" Find current buffer in NERDTree
map <F3> :NERDTreeFind<CR>

" Output the highlight rules under the cursor
map <F4> :echo "hi<" . synIDattr(synID(line("."),col("."),1),"name") . '> trans<' . synIDattr(synID(line("."),col("."),0),"name") . "> lo<" . synIDattr(synIDtrans(synID(line("."),col("."),1)),"name") . ">" . " FG:" . synIDattr(synIDtrans(synID(line("."),col("."),1)),"fg#")<CR>

" Toggle the undo history browser
nnoremap <F5> :UndotreeToggle<CR>

" Fuzzy-find a file in the current directory
nnoremap <C-p> :Files<CR>

" Files that NERDTree Ignores
let NERDTreeIgnore = ['\.swp$', '\.vagrant\/']

" wordwraps a paragraph
map <leader>q gqap

" starts the current project's vagrant instance
map <leader>v :!vagrant up<CR>

" reload vimrc file
nmap <leader>s :source ~/.vimrc<CR>

"-----------Commands and Functions----------"

" If the current buffer has never been saved, it will have no name,
" call the file browser to save it, otherwise just save it.
command! -nargs=0 -bar Update if &modified
                           \|    if empty(bufname('%'))
                           \|        browse confirm write
                           \|    else
                           \|        confirm write
                           \|    endif
                           \|endif
nnoremap <silent> <C-S> :<C-u>Update<CR>

" show NERDTree on open except for a git commit message
" (the exists() check keeps vim quiet before the plugins have been installed)
autocmd VimEnter * if exists(':NERDTree') && &filetype !=# 'gitcommit' | NERDTree | wincmd p | endif

"automatically close vim if NERDTree is the only buffer open
autocmd BufEnter * if tabpagenr('$') == 1 && winnr('$') == 1 && exists('b:NERDTree') && b:NERDTree.isTabTree() | call feedkeys(":quit\<CR>:\<BS>") | endif

"retab
map <leader>r :retab<CR>

" tabularize mappings
map <leader>t= :Tabularize /=<CR>
map <leader>t> :Tabularize /=><CR>
map <leader>t: :Tabularize /:<CR>
map <leader>t, :Tabularize /,<CR>

" Movement through buffers with shift and arrow keys
map <S-Right> :wincmd l <CR>
map <S-Left> :wincmd h <CR>
map <S-Up> :wincmd k <CR>
map <S-Down> :wincmd j <CR>

" Movement through tabs with cmd and arrow keys
map <D-Right> :tabnext<CR>
map <D-Left> :tabprevious <CR>

" Set filetypes based on directory locations and file extension
autocmd BufRead *.py set smartindent cinwords=if,elif,else,for,while,try,except,finally,def,class
autocmd BufWritePre *.py normal m`:%s/\s\+$//e ``
autocmd BufRead,BufNewFile *.html set filetype=php
autocmd BufRead,BufNewFile *.sass set filetype=css
autocmd BufRead,BufNewFile *.less set filetype=less
autocmd BufRead,BufNewFile *.scss set filetype=css
autocmd BufRead,BufNewFile .*rc set filetype=sh
autocmd BufNewFile,BufRead apache2/*.conf* setf apache
autocmd BufNewFile,BufRead apache2/conf/*.conf* setf apache
autocmd BufNewFile,BufRead apache2/conf.d/*.conf* setf apache
autocmd BufNewFile,BufRead apache/*.conf* setf apache
autocmd BufNewFile,BufRead apache/conf/*.conf* setf apache
autocmd BufNewFile,BufRead apache/conf.d/*.conf* setf apache
autocmd BufNewFile,BufRead httpd/*.conf* setf apache
autocmd BufNewFile,BufRead httpd/conf/*.conf* setf apache
autocmd BufNewFile,BufRead httpd/conf.d/*.conf* setf apache
autocmd BufRead,BufNewFile *.md set filetype=markdown

autocmd FileType python set omnifunc=pythoncomplete#Complete
autocmd FileType javascript set omnifunc=javascriptcomplete#CompleteJS
autocmd FileType html set omnifunc=htmlcomplete#CompleteTags
autocmd FileType css set omnifunc=csscomplete#CompleteCSS
autocmd FileType make set noexpandtab

autocmd FileType php set makeprg=php\ -l\ %
autocmd FileType php set errorformat=%m\ in\ %f\ on\ line\ %l

"if saving vimrc, automatically source it
autocmd! bufwritepost .vimrc source %

function! Trailspace ()
	%s/\s\+$//e
endfunction

function! Condenselines ()
	call Trailspace()
	%s/\n\{3,}/\r\r/e
endfunction

"map <leader>n :call Condenselines()<CR>

"sort lines by length
vmap <Leader>su ! awk '{ print length(), $0 \| "sort -n \| cut -d\\  -f2-" }'<cr>

" php namespace
function! IPhpInsertUse()
    call PhpInsertUse()
    call feedkeys('a',  'n')
endfunction
autocmd FileType php inoremap <Leader>n <Esc>:call IPhpInsertUse()<CR>
autocmd FileType php noremap <Leader>n :call PhpInsertUse()<CR>

autocmd FileType php inoremap <Leader>ns <Esc>:call PhpSortUse()<CR>
autocmd FileType php noremap <Leader>ns :call PhpSortUse()<CR>

function! IPhpExpandClass()
    call PhpExpandClass()
    call feedkeys('a', 'n')
endfunction
autocmd FileType php inoremap <Leader>nf <Esc>:call IPhpExpandClass()<CR>
autocmd FileType php noremap <Leader>nf :call PhpExpandClass()<CR>

" PHP-Doc configuration and key-mappings
autocmd FileType php inoremap <leader>c <ESC>:call PhpDocSingle()<CR>i
autocmd FileType php nnoremap <leader>c :call PhpDocSingle()<CR>
autocmd FileType php vnoremap <leader>c :call PhpDocRange()<CR>

let g:pdv_cfg_Author = "David Allen <trooper898@gmail.com>"
let g:pdv_cfg_autoEndFunction = 0 " Disable function end trailing comment
