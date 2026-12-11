" review-marks: review marks, comments in the code that start with the
" marker TODO(review[:topic]). ]r and [r move between the
" ones in the buffer, <leader>cm adds one above the line, and :ReviewMarks
" [topic] (<leader>cM) lists the repository's in the quickfix list, through
" the keys as the dotfiles map them and the command with its completion.
"
" The marker is put together here, so that this file itself has none for the
" dotfiles' git hook to refuse.
let g:suite_spec = expand('<sfile>')
execute 'source' fnameescape(expand('<sfile>:p:h') . '/helper/env.vim')
let s:suite = themis#suite('review-marks')

let s:tmp = resolve(tempname())
let s:repo = s:tmp . '/repo'

" The marker, of a topic or none
function! s:marker(...) abort
  return 'TODO(' . 'review' . (a:0 ? ':' . a:1 : '') . ')'
endfunction

function! s:suite.before_each() abort
  silent! only!
  silent! %bwipeout!
  call setqflist([], 'f')
  cd /
  call delete(s:tmp, 'rf')
  call mkdir(s:repo . '/src', 'p')
  call system('git -C ' . shellescape(s:repo) . ' init -q')
  execute 'cd' fnameescape(s:repo)
endfunction

function! s:suite.after() abort
  silent! %bwipeout!
  cd /
  call delete(s:tmp, 'rf')
endfunction

" Keys as typed; returns the messages they gave, and any error
function! s:type(keys) abort
  let v:errmsg = ''
  try
    let l:out = execute('call g:suite.feed(' . string(a:keys) . ')')
  catch
    return v:exception
  endtry
  return empty(v:errmsg) ? l:out : l:out . "\n" . v:errmsg
endfunction

" An Ex command; returns its messages, or the error it raised
function! s:run(cmd) abort
  try
    return execute(a:cmd)
  catch
    return v:exception
  endtry
endfunction

" A Python file with marks on lines 2 and 5, and words that aren't marks on
" 3 and 4
function! s:python() abort
  call writefile([
        \ 'def f():',
        \ '    # ' . s:marker() . ': is this needed?',
        \ '    # TODO(reviewer): not a mark',
        \ '    # TODO(review x): nor this',
        \ '    return 1  # ' . s:marker('retry') . ': why not back off?',
        \ '',
        \ ], s:repo . '/src/a.py')
  edit src/a.py
endfunction

""" ]r and [r

function! s:suite.next_and_previous_go_to_the_marks_in_the_buffer() abort
  call s:python()
  call s:type(']r')
  call assert_equal([2, 7], [line('.'), col('.')])
  call s:type(']r')
  call assert_equal([5, 17], [line('.'), col('.')])
  call s:type('[r')
  call assert_equal([2, 7], [line('.'), col('.')])
endfunction

function! s:suite.a_count_moves_that_many_marks() abort
  call s:python()
  call s:type('2]r')
  call assert_equal(5, line('.'))
  call s:type('``')
  call assert_equal(1, line('.'), 'the jump is in the jump list')
endfunction

" 'wrapscan' is off in the dotfiles: past the last mark, the cursor stays
function! s:suite.past_the_last_mark_it_says_so() abort
  call s:python()
  call cursor(5, 20)
  let l:out = s:type(']r')
  call assert_equal(5, line('.'))
  call assert_match('review-marks: no review mark after this', l:out)
  call cursor(1, 1)
  call assert_match('review-marks: no review mark before this', s:type('[r'))
endfunction

""" <leader>cm

function! s:suite.add_puts_a_mark_above_the_line_as_a_comment() abort
  call s:python()
  call cursor(5, 1)
  call s:type(" cm\<C-U>" . s:marker() . ": is 1 right?\<CR>")
  call assert_equal('    # ' . s:marker() . ': is 1 right?', getline(5))
  call assert_equal('    return 1', getline(6)[:11])
  call assert_equal(5, line('.'))
endfunction

" The prompt starts with the marker of the topic last typed there
function! s:suite.add_keeps_the_topic_typed() abort
  call writefile(['a', 'b', 'c'], s:repo . '/src/b.c')
  edit src/b.c
  setlocal commentstring=/*\ %s\ */
  call cursor(2, 1)
  call s:type(" cm\<C-U>" . s:marker('retry') . ": one\<CR>")
  call cursor(4, 1)
  call s:type(" cmtwo\<CR>")
  call assert_equal(['a', '/* ' . s:marker('retry') . ': one */', 'b',
        \ '/* ' . s:marker('retry') . ': two */', 'c'], getline(1, '$'))
endfunction

function! s:suite.add_completes_the_marker_of_a_topic() abort
  call writefile(['# ' . s:marker('rename') . ': x', '# ' . s:marker('retry') . ': y'], s:repo . '/c.py')
  call s:python()
  call cursor(1, 1)
  call s:type(" cm\<C-U>TODO(" . "review:ren\<Tab>look here\<CR>")
  call assert_equal('# ' . s:marker('rename') . ': look here', getline(1))
endfunction

function! s:suite.add_without_the_marker_adds_it() abort
  call s:python()
  call cursor(1, 1)
  call s:type(" cm\<C-U>look here\<CR>")
  call assert_equal('# ' . s:marker() . ': look here', getline(1))
endfunction

function! s:suite.add_cancelled_adds_nothing() abort
  call s:python()
  call s:type(" cmabc\<Esc>")
  call assert_equal(6, line('$'))
  call assert_false(&modified)
endfunction

" From visual mode, the mark goes above the selection's first line, however
" it was selected
function! s:suite.add_on_a_selection_goes_above_it() abort
  for l:select in ['3GVjj', '5GVkk', '4Gvk', "3G\<C-V>jj"]
    call s:python()
    call s:type(l:select . " cm\<C-U>" . s:marker('sel') . ": these\<CR>")
    call assert_equal(['    # ' . s:marker('sel') . ': these', '    # TODO(reviewer): not a mark'],
          \ getline(3, 4), l:select)
    call assert_equal([3, 'n'], [line('.'), mode()], l:select)
    silent! bwipeout!
  endfor
endfunction

function! s:suite.add_on_a_selection_cancelled_adds_nothing() abort
  call s:python()
  call s:type("3GVj cmabc\<Esc>")
  call assert_equal(6, line('$'))
  call assert_false(&modified)
endfunction

""" :ReviewMarks

" Committed or not, from anywhere in the repository; not the ignored files
function! s:repo_with_marks() abort
  call writefile(['src/ignored.py'], s:repo . '/.gitignore')
  call writefile(['x  # ' . s:marker('retry') . ': back off?'], s:repo . '/src/ignored.py')
  call writefile(['', '// ' . s:marker() . ': name'], s:repo . '/top.js')
  call system('git -C ' . shellescape(s:repo) . ' add top.js')
  call s:python()
  cd src
endfunction

function! s:items() abort
  return map(getqflist(), '[fnamemodify(bufname(v:val.bufnr), ":p")[len(s:repo) + 1:],'
        \ . ' v:val.lnum, v:val.col, v:val.text]')
endfunction

function! s:suite.list_puts_every_mark_in_the_quickfix_list() abort
  call s:repo_with_marks()
  call s:type(' cM')
  call assert_equal([
        \ ['src/a.py', 2, 7, s:marker() . ': is this needed?'],
        \ ['src/a.py', 5, 17, s:marker('retry') . ': why not back off?'],
        \ ['top.js', 2, 4, s:marker() . ': name'],
        \ ], s:items())
  call assert_equal('Review marks', getqflist({'title': 1}).title)
  call assert_equal('qf', &filetype, 'the quickfix window is open')
endfunction

function! s:suite.list_of_a_topic() abort
  call s:repo_with_marks()
  ReviewMarks retry
  call assert_equal([['src/a.py', 5, 17, s:marker('retry') . ': why not back off?']], s:items())
  call assert_equal('Review marks: retry', getqflist({'title': 1}).title)
endfunction

function! s:suite.list_completes_the_topics() abort
  call s:repo_with_marks()
  call writefile(['# ' . s:marker('rename') . ': x', '# ' . s:marker('retry') . ': y'], s:repo . '/c.py')
  call assert_equal('ReviewMarks rename retry', s:complete('ReviewMarks '))
  call assert_equal('ReviewMarks rename', s:complete('ReviewMarks ren'))
endfunction

function! s:complete(line) abort
  call feedkeys(':' . a:line . "\<C-A>\<C-B>\"\<CR>", 'xt')
  return @:[1:]
endfunction

function! s:suite.list_with_none_says_so() abort
  call s:python()
  call setqflist([], ' ', {'title': 'Before'})
  call assert_match('review-marks: no review marks of topic nope', s:run('ReviewMarks nope'))
  call assert_equal('Before', getqflist({'title': 1}).title, 'the list is left as it was')
  call delete(s:repo . '/src/a.py')
  call assert_match('review-marks: no review marks', s:run('ReviewMarks'))
endfunction

" Outside a repository, the marks under the current directory
function! s:suite.list_outside_a_repository() abort
  call delete(s:repo . '/.git', 'rf')
  call s:python()
  ReviewMarks retry
  call assert_equal([['src/a.py', 5, 17, s:marker('retry') . ': why not back off?']], s:items())
endfunction
