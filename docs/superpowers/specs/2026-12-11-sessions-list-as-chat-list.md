# The sessions list reads as a chat list

2026-12-11. Asked for by Jeff: the left of the Super + U panel should look like a
messaging app's list (a face, a name, and under it what the other side last said),
so the answers can be read down the list without going to each session.

## Why

Answers are written conclusion first. A row that shows how the answer begins shows
the conclusion, so the whole list is read at a glance.

## What a row is

- A round face in the window's colour with the first letter of the session's name.
  A green ring when its answer has not been read.
- The name, bold when unread or chosen.
- Under it, one line:
  - at work: `正在輸入…`, in the working colour, blinking as before;
  - said to from here and not yet taken up, or asked something not yet answered: `你：` and what was said;
  - otherwise the first line of words of its answer, markdown marks taken off;
  - no answer yet: `你：` and what was last asked, or `還沒有回覆`.
- At the right: how long ago an unread answer came (`剛剛`, `3 分`, `2 時`, `1 天`) and a
  green dot; `背景` for a session kept in the background.

## What went

The headings over each group (新回覆, 已送出・在跑, 已讀・等你回, 已關閉). Jeff chose to
drop them: the row says its own state, and the height they took pays for the second
line. The order is unchanged (unread, at work, read, closed).

## Approaches

1. Change only how a row is drawn, from what each session already carries (`reply`,
   `last`, `stale`, `busy`, `done`, `doneAt`, `hue`). Chosen: nothing new is read.
2. Have the helper work out a summary line per session. Not needed: the first line
   of the answer already is one.

## Not done

- A picture for a face: a session has none.
- Anything on the right-hand side of the panel.

## Cost

A row is about twice as tall, so about half as many fit without scrolling.
