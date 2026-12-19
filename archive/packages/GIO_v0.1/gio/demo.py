"""Run an actual learned analogy and render its coordinates to an SVG."""
import json
from pathlib import Path
from cli import Assistant


def main():
    root = Path(__file__).parent
    a = [[0,0],[2,0],[2,1],[0,3]]
    b = [[4,0],[4,2],[3,2],[1,0]]
    c = [[0,0],[3,0],[1,1],[0,2]]
    text = '유추 '+json.dumps({'A':a,'B':b,'C':c})
    result = Assistant().answer(text)
    (root/'demo_result.json').write_text(json.dumps({'command':text,'result':result},ensure_ascii=False,indent=2),encoding='utf-8')
    if result['status'] != 'verified_under_assumptions':
        raise RuntimeError(result)
    clouds = [a,b,c,result['points']]
    colors = ['#2563eb','#ea580c','#16a34a','#9333ea']
    svg = ['<svg xmlns="http://www.w3.org/2000/svg" width="1040" height="360" viewBox="0 0 1040 360">',
           '<rect width="1040" height="360" fill="#f8fafc"/>',
           '<text x="28" y="35" font-family="sans-serif" font-size="22" fill="#0f172a">GIO: A → B, C → D</text>',
           '<text x="28" y="61" font-family="sans-serif" font-size="13" fill="#475569">Learned rotation proposal + geometric relaxation. Same transform assumed for C.</text>']
    for index, cloud in enumerate(clouds):
        left = 20 + index*255
        svg.append(f'<rect x="{left}" y="80" width="240" height="240" rx="12" fill="white" stroke="#cbd5e1"/>')
        svg.append(f'<text x="{left+14}" y="105" font-family="sans-serif" font-size="18">{"ABCD"[index]}</text>')
        def screen(p):
            return left+35+p[0]*40, 290-p[1]*40
        svg.append(f'<path d="M {left+25} 290 H {left+220} M {left+35} 300 V 120" stroke="#cbd5e1" fill="none"/>')
        path = ' '.join(f'{screen(p)[0]:.2f},{screen(p)[1]:.2f}' for p in cloud)
        svg.append(f'<polygon points="{path}" fill="#dbeafe" fill-opacity=".25" stroke="#64748b" stroke-width="2"/>')
        for j,p in enumerate(cloud):
            px,py = screen(p)
            svg.append(f'<circle cx="{px:.2f}" cy="{py:.2f}" r="5" fill="{colors[j]}"/>')
            svg.append(f'<text x="{px+7:.2f}" y="{py-7:.2f}" font-family="sans-serif" font-size="11" fill="#334155">{j+1}</text>')
    svg.append('<text x="28" y="345" font-family="sans-serif" font-size="12" fill="#475569">Colors indicate ordered point correspondences. Numerical consistency is not a universal truth guarantee.</text></svg>')
    (root/'demo.svg').write_text('\n'.join(svg),encoding='utf-8')
    print(json.dumps(result,ensure_ascii=False,indent=2))


if __name__ == '__main__':
    main()
