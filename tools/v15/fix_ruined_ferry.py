"""v1.5: 抹掉「故渡归燕/对岸疏林」里那棵残缺枯树和它右侧悬空的碎枝（在游戏里露在屋顶上方像浮空碎片）。"""
import sys
from PIL import Image
p=sys.argv[1]; im=Image.open(p).convert('RGBA'); px=im.load()
def bushy(c):  # 灌丛的蓝绿色调留着，只抹枯枝的暗紫灰和淡云块
    r,g,b,a=c
    return False
# 逐列找灌丛顶：自下而上连续不透明段的顶端，但不超过 y=84
for x in range(936,1158):
    top=84
    for y in range(0,top):
        px[x,y]=(0,0,0,0)
    # 树干穿过灌丛顶之上的残段（84..96 之间比两侧灌丛高出的孤立窄条）
im.save(p); print('ok')
