" vim-prompts with Claude Code as the agent (a stand-in `claude` on PATH),
" in a Vim terminal rather than tmux.
"
" #Note: the flags are checked against `claude --help` only, whose
" --permission-mode choices are acceptEdits, auto, bypassPermissions, manual,
" dontAsk and plan.
let g:suite_spec = expand('<sfile>')
execute 'source' fnameescape(expand('<sfile>:p:h') . '/helper/env.vim')
let s:suite = themis#suite('vim-prompts-claude')

let s:tmp = resolve(tempname())
call mkdir(s:tmp . '/bin', 'p')
call writefile(['#!/bin/sh'], s:tmp . '/bin/claude')
call setfperm(s:tmp . '/bin/claude', 'rwxr-xr-x')
let $PATH = s:tmp . '/bin:' . $PATH
let g:prompts_agent = 'claude'
let g:dispatch_no_tmux_start = 1

function! s:suite.after() abort
  silent! %bwipeout!
  call delete(s:tmp, 'rf')
endfunction

function! s:suite.ask_mode_starts_it_in_manual_permission_mode() abort
  silent! bwipeout ai-preview://
  AiPreview =ask -- hi
  let l:line = &l:statusline
  wincmd p
  call assert_match('would run: claude --settings {"tui":"default"} --permission-mode manual <prompt>%=',
        \ l:line)
endfunction
