#!/usr/bin/env python3
import pathlib,json
r=pathlib.Path(__file__).parent
out=[(r/"src/index-head.html").read_text()]
for rel in json.loads((r/"src/manifest.json").read_text()):
 out.append("<script>\n/* module: "+rel+" */\n"+(r/rel).read_text()+"\n</script>\n")
out.append((r/"src/index-tail.html").read_text())
(r/"index.html").write_text("".join(out));print("index.html",len("".join(out)))
