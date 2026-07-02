const fs = require('fs');
const path = require('path');

const root = '/Users/parksang-won/StudioProjects/sangwon/weather_app/.understand-anything/intermediate';

const fileNodes = JSON.parse(fs.readFileSync(path.join(root, 'phase4-filenodes.json'), 'utf8'));
const importEdges = JSON.parse(fs.readFileSync(path.join(root, 'phase4-importedges.json'), 'utf8'));
const allEdgesRaw = JSON.parse(fs.readFileSync(path.join(root, 'phase4-alledges.json'), 'utf8'));

const fileNodeIds = new Set(fileNodes.map(n => n.id));

// Keep only edges where both source and target are file-level nodes (present in fileNodes list)
const allEdges = allEdgesRaw.filter(e => fileNodeIds.has(e.source) && fileNodeIds.has(e.target));

const out = {
  fileNodes,
  importEdges,
  allEdges,
};

const outPath = '/Users/parksang-won/StudioProjects/sangwon/weather_app/.understand-anything/tmp/ua-arch-input.json';
fs.writeFileSync(outPath, JSON.stringify(out, null, 2));
console.log('fileNodes:', fileNodes.length, 'importEdges:', importEdges.length, 'allEdges(filtered):', allEdges.length, 'allEdges(raw):', allEdgesRaw.length);
