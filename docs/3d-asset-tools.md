# 共用 3D 素材製作工具

| 製作需求 | 工具與用法 |
| --- | --- |
| 快速比較尺寸、輪廓或零件位置 | 用本庫的 Three.js skill 建立參數化模型。例如調整同一扇門的寬度和鉸鏈位置，匯出 GLB，再用多視角預覽檢查門板與門框的間隙。[procedural-game-models](../skills/procedural-game-models/SKILL.md) |
| 製作有機造型 | Blender 可用體素重建、膨脹與平滑處理生物或柔軟道具的外形。這些操作可在背景執行，精細筆刷雕刻適合在互動視窗完成。[雕刻工作流程](https://github.com/EL4CTEO/blender-skills/blob/main/skills/blender-sculpting/SKILL.md) |
| 製作角色動作 | 用 Blender 建骨架、調整蒙皮權重，再製作走路、起跳或落地等動畫片段。循環動作可檢查首尾是否跳格。[骨架與蒙皮](https://github.com/EL4CTEO/blender-skills/blob/main/skills/blender-character-rigging/SKILL.md) · [動畫](https://github.com/EL4CTEO/blender-skills/blob/main/skills/blender-animation/SKILL.md) |
| 交付給遊戲引擎 | Blender 的資產檢查可找出法線反向、貼圖遺失等問題。匯出工具提供 Godot 的 GLB 預設，匯入後可在遊戲尺度下核對模型大小與動畫播放。[資產檢查](https://github.com/EL4CTEO/blender-skills/blob/main/skills/blender-asset-qa/SKILL.md) · [引擎匯出](https://github.com/EL4CTEO/blender-skills/blob/main/skills/blender-export-pipelines/SKILL.md) |

Blender Agent Skills 採 MIT 授權。作者列出的需求是 Blender 5.2 LTS 以上，並標示已在 5.3 驗證。一般工作可在背景執行 Blender，要操作已開啟的 Blender 視窗時可搭配 Blender MCP。[工具庫與使用條件](https://github.com/EL4CTEO/blender-skills)
