# RestedXP Guides

Targets the classic guide layout in GuideWindow.lua. RXPFrame owns GuideName,
Footer, BottomFrame, ScrollChild.framePool and CurrentStepFrame.framePool.
Use the keyed header and footer because both share the same global name.
Hide only their banner textures. Use flat backdrops tinted from the EUI palette
so the guide keeps its clickable quest text, logo, tick boxes, resize grip,
scroll controls and step numbering. Honor native row alpha and hover.

Height changes discover new pooled frames after guide and step rebuilds.
Backdrop hooks restore styling after RestedXP repaints. Guide and step
settings are independent of auction controls. The V2 guide, map arrow,
tips outside the step pool and settings dialogs are outside this skin.

Check guide switching, completing a step, dragging, resizing and scrolling.

The Classic look keeps the original RestedXP guide and active steps. Read the profile look at installation and fall back to the active window slot on older EUI versions. Reload after switching looks.

## History

- 3.3.0: added.
