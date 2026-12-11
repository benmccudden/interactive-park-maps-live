param(
  [Parameter(Mandatory)][string]$Source,   # the Bluegum Reach map page, as published (index.html)
  [string]$Layout                          # optional: layout/main.json saved from the map's editor
)
# Builds the website's two Bluegum copies from ONE map source, so the 3D map, the hero map,
# and the A4 preview / Print (drawn by the live copy from the same layout) never drift apart.
#   bluegum-3d.html   interactive, view-only: light colours, spins, Print + A4 hand-off to the page
#   bluegum-hero.html display-only: no panels, no dragging, always spinning
# If -Layout is given, the saved layout is baked into the source too (so the map, its exports and
# both copies all start from the same layout).
$ErrorActionPreference = 'Stop'
$utf8 = New-Object Text.UTF8Encoding $false
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
function Swap([string]$t, [string]$old, [string]$new, [switch]$Optional) {
  $n = ([regex]::Matches($t, [regex]::Escape($old))).Count
  if ($Optional -and $n -eq 0) { return $t }
  if ($n -ne 1) { throw "expected 1 match, found $n for: $old" }
  return $t.Replace($old, $new)
}
$t = [IO.File]::ReadAllText($Source)

if ($Layout) {
  $saved = (Get-Content $Layout -Raw | ConvertFrom-Json).json
  if (-not $saved.StartsWith('[')) { throw 'saved layout is not an array' }
  $m = [regex]::Match($t, 'const DEFAULT_ITEMS = (\[.*?\]);\r?\n')
  if (-not $m.Success) { throw 'DEFAULT_ITEMS not found' }
  $t = $t.Substring(0, $m.Groups[1].Index) + $saved.Replace('<', '<') + $t.Substring($m.Groups[1].Index + $m.Groups[1].Length)
  [IO.File]::WriteAllText($Source, $t, $utf8)
  "baked saved layout into $Source"
}

# live copy
$l = $t
$l = Swap $l ':root{color-scheme:light dark;' ':root{color-scheme:light;'
$l = Swap $l '<button id="vspin" aria-pressed="false">Spin</button>' '<button id="vspin" aria-pressed="true">Spin</button>'
$l = Swap $l 'controls.autoRotateSpeed = 0.8;' "controls.autoRotateSpeed = 0.8;`ncontrols.autoRotate = true;   // open in the 3D view, slowly spinning"
$l = Swap $l ' Randomly generated sample park. Not a real place.</p>' '</p>' -Optional
$l = [regex]::Replace($l, '  <p id="note">[^<]*</p>\r?\n', '', 1)   # the website says how to use the map itself
# no colour picker on the website: always the park's own colours, whatever was saved before
$l = Swap $l '</style>' "#paint,#schemes{display:none!important}`n</style>"
$l = Swap $l 'try { const v = localStorage.getItem(SKEY); if (v && SCHEMES[v]) schemeName = v; } catch (_) {}' '// website copy: no colour picker, always the park''s own colours'
$l = [regex]::Replace($l, "addEventListener\('storage', e => \{ if \(e\.key === SKEY[^\n]*\n", '', 1)
$l = [regex]::Replace($l, "addEventListener\('pageshow', \(\) => \{ try \{ const v = localStorage\.getItem\(SKEY\)[^\n]*\n", '', 1)
if ($l.Contains('localStorage.getItem(SKEY)')) { throw 'saved colours still read' }
# Close (on the full-screen live map page) and Full screen (in the home page section) buttons
$closeCss = @'
#closeMap,#fsMap{align-self:center;color:#fff;border:1.5px solid rgba(255,255,255,.55);display:inline-flex;align-items:center;gap:8px}
#closeMap[hidden],#fsMap[hidden]{display:none}
#print[hidden]+#closeMap,#print[hidden]+#closeMap+#fsMap{margin-left:auto}
#closeMap:hover,#fsMap:hover{background:rgba(255,255,255,.12)}
@media(max-width:600px){#closeMap .lbl,#fsMap .lbl{display:none}#closeMap,#fsMap{position:absolute;right:12px;top:50%;transform:translateY(-50%);padding:0;width:44px;justify-content:center}header.has-close{padding-right:124px}header.has-close #print{right:64px}}
'@
$printCss = '@media(max-width:600px){header{position:relative;padding-right:72px}#print .lbl{display:none}#print{position:absolute;right:12px;top:50%;transform:translateY(-50%);padding:0;width:44px;justify-content:center}}'
$l = Swap $l "$printCss`n" ("$printCss`n" + $closeCss.Replace("`r`n", "`n").TrimEnd("`n") + "`n")
$closeBtns = '<button id="closeMap" type="button" hidden aria-label="Close the live map and go back" title="Close the full-screen map"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" style="vertical-align:-3px;margin-right:6px"><path d="M6 6l12 12M18 6L6 18"/></svg><span class="lbl">Close</span></button><button id="fsMap" type="button" hidden aria-label="Open the map full screen" title="Open the map full screen"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" style="vertical-align:-3px;margin-right:6px"><path d="M4 9V4h5M20 9V4h-5M4 15v5h5M20 15v5h-5"/></svg><span class="lbl">Full screen</span></button>'
$l = Swap $l '<span class="lbl">Print</span></button></header>' ('<span class="lbl">Print</span></button>' + $closeBtns + '</header>')
$closeJs = @'
<script>
(function(){
var c=document.getElementById('closeMap'),f=document.getElementById('fsMap');if(!c||!f||window.parent===window)return;
addEventListener('message',function(e){
  if(e.source!==window.parent||!e.data)return;
  if(e.data.type==='campatlas-show-close'){c.hidden=false;f.hidden=true;c.closest('header').classList.add('has-close')}
  else if(e.data.type==='campatlas-show-fullscreen'){f.hidden=false;c.hidden=true;f.closest('header').classList.add('has-close')}
});
c.addEventListener('click',function(){window.parent.postMessage({type:'campatlas-close'},'*')});
f.addEventListener('click',function(){window.parent.postMessage({type:'campatlas-fullscreen'},'*')});
window.parent.postMessage({type:'campatlas-close-hello'},'*');
})();
</script>
'@
$l = Swap $l "`n</body>" ("`n" + $closeJs.Replace("`r`n", "`n").TrimEnd("`n") + "`n</body>")
$hand = @'
  // view-only copy embedded in the Interactive Park Maps website: no editing or saved layout.
  // It sends the website an image of the A4 page, and Print hands the finished PDF to the website to save.
  if (parent === window) {   // opened on its own page (Try the 3D Map): Print saves the A4 PDF to this device
    if (window.jspdf) {
      downloads = {save: o => { const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([o.data], {type: 'application/pdf'})); a.download = o.filename; document.body.appendChild(a); a.click(); a.remove(); setTimeout(() => URL.revokeObjectURL(a.href), 60000); return Promise.resolve(); }};
      $('print').hidden = false;
    }
    return;
  }
  window.ipmEmbed = true;   // the A4 preview follows colour changes and directions
  addEventListener('message', e => {
    if (e.source !== parent || !e.data || e.data.type !== 'campatlas-print-ready' || !window.jspdf) return;
    downloads = {save: o => { parent.postMessage({type: 'campatlas-save', data: o.data}, '*'); return Promise.resolve(); }};
    $('print').hidden = false;
  });
  parent.postMessage({type: 'campatlas-print-hello'}, '*');
  try { parent.postMessage({type: 'campatlas-a4', src: flatMapCanvas().toDataURL('image/jpeg', 0.88)}, '*'); } catch (_) {}
  return;
'@
$l = [regex]::Replace($l, "  if \(!window\.claude \|\| !claude\.use\) return;\r?\n(?=  const user = await claude\.use\('user'\);)", ($hand -replace '\$', '$$$$') + "`n", 1)
if (-not $l.Contains("campatlas-print-hello")) { throw 'hand-off block not added' }
[IO.File]::WriteAllText("$here\bluegum-3d.html", $l, $utf8)

# hero copy
$h = $l
$h = Swap $h '</style>' "header,footer,#legend,#compass,#controls,#note,#edbar,#det,#sitepop,#paint,#schemes{display:none!important}`n#stage canvas{cursor:default}`nhtml,body,#stage{background:transparent!important}`n</style>"
$h = Swap $h 'scene.background.set(SC.sky);' '/* hero: no background, the map floats on the page */'
$h = Swap $h 'scene.background = new THREE.Color(SC.sky);' 'scene.background = null;   // hero: transparent'
$h = Swap $h 'scene.add(table);' 'scene.add(table); table.visible = false;   // hero: no ground plane'
$h = Swap $h 'new THREE.WebGLRenderer({antialias: true})' 'new THREE.WebGLRenderer({antialias: true, alpha: true})'
$h = Swap $h 'const views = { d3: [[-20, 150, 235],[0,-2,10]]' 'const views = { d3: [[-40, 300, 470],[0,-2,10]]'   # hero: further back, so the whole park clears the frame as it spins
$h = Swap $h 'controls.autoRotate = true;   // open in the 3D view, slowly spinning' "controls.autoRotate = true;   // hero: always slowly spinning`ncontrols.enabled = false; controls.autoRotateSpeed = 0.6;"
$h = Swap $h '  window.ipmEmbed = true;' "  // hero copy: display only, no Print; it only sends the home page its 2D map, print and screen views`n  try { parent.postMessage({type: 'campatlas-a4', src: flatMapCanvas().toDataURL('image/jpeg', 0.88), screen: flatMapCanvas('screen').toDataURL('image/jpeg', 0.88)}, '*'); } catch (_) {}`n  return;`n  window.ipmEmbed = true;"
$h = Swap $h '<title>Bluegum Reach Tourist Park 3D</title>' '<title>Bluegum Reach Tourist Park 3D (hero)</title>'
[IO.File]::WriteAllText("$here\bluegum-hero.html", $h, $utf8)
'built bluegum-3d.html and bluegum-hero.html from one source'
