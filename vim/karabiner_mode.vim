" Syncs classic Vim Normal/Visual mode state to a Karabiner-Elements variable
" so long-pressing j/k/l repeats cursor movement in Normal/Visual mode
" while keeping home-row modifiers unchanged in Insert/Command/Terminal modes.
"
" Usage:
"   Copy this file to ~/.vim/plugin/karabiner_mode.vim
"   (or add `source /path/to/karabiner_mode.vim` to your ~/.vimrc)

if exists('g:loaded_karabiner_mode')
  finish
endif
let g:loaded_karabiner_mode = 1

let s:karabiner_cli = get(g:, 'karabiner_cli_path',
      \ '/Library/Application Support/org.pqrs/Karabiner-Elements/bin/karabiner_cli')
let s:karabiner_var = get(g:, 'karabiner_vim_normal_var', 'vim_normal_mode')

" Silently no-op on systems where Karabiner-Elements is not installed.
if !executable(s:karabiner_cli)
  finish
endif

let s:last_value = -1
let s:in_flight = 0
let s:pending_value = -1

function! s:IsRepeatMode(m) abort
  return a:m ==# 'n' || a:m ==# 'nt' || a:m ==# 'v' || a:m ==# 'V' || a:m ==# "\x16"
endfunction

function! s:OnJobExit(job, status) abort
  let s:in_flight = 0
  if s:pending_value != -1
    let l:next = s:pending_value
    let s:pending_value = -1
    call s:DispatchAsync(l:next)
  endif
endfunction

function! s:DispatchAsync(value) abort
  if s:in_flight
    let s:pending_value = a:value
    return
  endif

  let l:payload = printf('{"%s":%d}', s:karabiner_var, a:value)
  let l:cmd = [s:karabiner_cli, '--set-variables', l:payload]

  if exists('*job_start')
    let s:in_flight = 1
    let l:job = job_start(l:cmd, {'exit_cb': function('s:OnJobExit')})
    if job_status(l:job) ==# 'fail'
      let s:in_flight = 0
    endif
  else
    let l:shell_cmd = shellescape(s:karabiner_cli) . ' --set-variables ' . shellescape(l:payload)
    silent! call system(l:shell_cmd)
  endif
endfunction

function! s:SetKarabinerVar(value, sync, force) abort
  if !a:force && s:last_value == a:value
    return
  endif
  let s:last_value = a:value

  if a:sync
    let s:pending_value = -1
    let l:payload = printf('{"%s":%d}', s:karabiner_var, a:value)
    let l:shell_cmd = shellescape(s:karabiner_cli) . ' --set-variables ' . shellescape(l:payload)
    silent! call system(l:shell_cmd)
    return
  endif

  call s:DispatchAsync(a:value)
endfunction

function! s:SyncMode(m, force) abort
  let l:val = s:IsRepeatMode(a:m) ? 1 : 0
  call s:SetKarabinerVar(l:val, 0, a:force)
endfunction

augroup KarabinerModeSync
  autocmd!
  if exists('##ModeChanged')
    autocmd ModeChanged *:* call s:SyncMode(v:event.new_mode, 0)
  else
    autocmd InsertEnter,CmdlineEnter * call s:SetKarabinerVar(0, 0, 0)
    autocmd InsertLeave,CmdlineLeave * call s:SyncMode(mode(1), 0)
    autocmd CursorHold,CursorMoved * call s:SyncMode(mode(1), 0)
  endif
  autocmd VimEnter,FocusGained,VimResume * call s:SyncMode(mode(1), 1)
  autocmd FocusLost,VimSuspend * call s:SetKarabinerVar(0, 0, 1)
  autocmd VimLeavePre * call s:SetKarabinerVar(0, 1, 1)
augroup END

" Sync immediately if sourced after startup.
call s:SyncMode(mode(1), 1)
