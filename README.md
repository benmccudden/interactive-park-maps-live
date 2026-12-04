# Interactive Park Maps website

Sales site for Interactive Park Maps: 3D interactive caravan park maps with a printable A4 site map ($399, 48-hour turnaround).

- `index.html` – home page (hero, benefits, A4 map, pricing, order form, about, contact)
- `how-it-works.html`, `live-map.html` – the other pages
- `assets/` – logo, icons and photos
- `bluegum-3d.html`, `bluegum-hero.html` – the sample map (Bluegum Reach Tourist Park, a made-up park), built from `source/bluegum-map.html`
- `sync-bluegum.ps1` – rebuilds the two sample-map copies from the source:

```powershell
.\sync-bluegum.ps1 -Source .\source\bluegum-map.html
```

Add `-Layout <layout.json>` to bake a layout saved from the map's editor into the source first.
