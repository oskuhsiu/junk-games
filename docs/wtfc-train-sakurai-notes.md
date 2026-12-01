# sakurai-skill 在 WTFC 火車模式的用法

查核日期 2026-11-27。`sakurai-skill` 適合用來檢查推桿手感、停站節奏和玩家能否看懂乘客的反應。它是以櫻井政博頻道 257 支正片的自動字幕製作的非官方 AI 摘要。GitHub 連結固定於查核的提交。原則依摘要整理，列車案例是套用到 WTFC 的試玩觀察項目。 [專案 README](https://github.com/kociden/sakurai-skill/blob/913dc46b9dedc5e0b12e3834d25d684cf8213f87/README.md) · [技能使用方式](https://github.com/kociden/sakurai-skill/blob/913dc46b9dedc5e0b12e3834d25d684cf8213f87/skills/sakurai/SKILL.md#L185-L191) · [櫻井政博原始頻道](https://www.youtube.com/@sora_sakurai_jp)

## 可用的設計檢查

| 原則 | 在 WTFC 試玩時觀察 |
| --- | --- |
| 操作後立刻有反應。 [#104 操作回饋](https://github.com/kociden/sakurai-skill/blob/913dc46b9dedc5e0b12e3834d25d684cf8213f87/skills/sakurai/references/planning.md#L64-L67) | 換段時立刻看得出所選段位或目標速度，實際車速再逐步跟上。按車門時，玩家能分辨門已開啟或開門條件還未滿足。 |
| 以畫面上的物件傳達狀態，畫面資訊隨情境出現。 [#238、#252 圖像提示與 HUD](https://github.com/kociden/sakurai-skill/blob/913dc46b9dedc5e0b12e3834d25d684cf8213f87/skills/sakurai/references/ui.md#L74-L81) | 進站時，玩家能從停止線判斷停哪裡，也能從排隊線和乘客站位看懂哪裡可以上車。列車靠近月台時再觀察玩家需要哪些距離或門狀態提示。 |
| 保持遊玩節奏，量出沒有操作或進度的時間。 [#073 節奏](https://github.com/kociden/sakurai-skill/blob/913dc46b9dedc5e0b12e3834d25d684cf8213f87/skills/sakurai/references/specs.md#L35-L39) | 記錄開門到首位乘客動作、最後一位乘客完成到可發車的時間。觀察玩家是否能看出正在下車、正在上車、上下車已完成。 |
| 讓玩家在做選擇時能估計風險和回報。 [#006 風險與回報](https://github.com/kociden/sakurai-skill/blob/913dc46b9dedc5e0b12e3834d25d684cf8213f87/skills/sakurai/references/gameplay.md#L5-L10) | 載了有期限的乘客後，觀察玩家在扳道岔前能否知道哪條支線會經過目的站，以及趕路和提前減速之間的取捨。 |
| 做對的事要有看得見的回饋。 [#095 肯定玩家](https://github.com/kociden/sakurai-skill/blob/913dc46b9dedc5e0b12e3834d25d684cf8213f87/skills/sakurai/references/planning.md#L60-L62) · [#032 音效優先級](https://github.com/kociden/sakurai-skill/blob/913dc46b9dedc5e0b12e3834d25d684cf8213f87/skills/sakurai/references/sound.md#L10-L13) | 目的站下車時，玩家能把看到的 `+1` 與該次送達連起來。觀察超時離車時能否理解收入為零，及車門或入帳音是否被行車聲蓋過。 |
| 把教學放進正式玩法中。 [#085 自然的教學](https://github.com/kociden/sakurai-skill/blob/913dc46b9dedc5e0b12e3834d25d684cf8213f87/skills/sakurai/references/planning.md#L54-L58) | 讓第一次玩的玩家從起站載客，在下一站完成第一次送達。記下第一次看錯停止線、拉錯段位或漏開車門的位置。 |
| 讓可調參數容易反覆比較。 [#046 調校方式](https://github.com/kociden/sakurai-skill/blob/913dc46b9dedc5e0b12e3834d25d684cf8213f87/skills/sakurai/references/tech.md#L10-L13) | 用同一組站距和乘客，逐項比較段位速度、加減速時間、停靠容差及乘客耐心。記錄數值、停靠誤差和玩家多做了幾次修正。 |

## 一組可以重跑的試玩情境

1. 用三個測試站 A、B、C。讓 A 站候車的兩人分別去 B、C。讓初次玩的玩家停在 A，先觀察關門時隊伍的狀態，再開門載客。
2. 到 B 先觀察停止位置與車門對線。開門後，到 B 的人下車並入帳 1 元，去 C 的人留車，B 的隊伍等下車完成才上車。再試一次停得稍遠，觀察玩家能否從畫面判斷為何隊伍還在等。
3. 比較直接去 C 和繞路至超時。記下玩家看到什麼訊號才知道有人已超時、何時能下車，以及離車時有沒有入帳。超時發生在途中時，記錄實際離車是否遵守玩家開門的條件。

每輪記下推桿輸入到可見回饋的時間、停靠誤差、開門到上下車完成的時間、正確送達人數、超時離車人數與收入。初次試玩者的停頓和誤操作也納入紀錄。其他遊戲的停靠和載客案例見 [火車模式玩法調查](wtfc-train-game-research.md)。
