// The Plex and request server code, shared by the coverage gate and the lint.
import { readdirSync } from 'node:fs';
import { posix } from 'node:path';

const { join } = posix;

export function mediaServerFiles() {
  return [
    ...readdirSync('source').filter((name) => /^MediaServer.*\.brs$/.test(name)).map((name) => join('source', name)),
    'source/ProfilePlex.brs',
    ...readdirSync('components').filter((name) => /^MediaServer.*\.brs$/.test(name)).map((name) => join('components', name)),
    'components/MediaXtreamIndex.brs',
    'components/MediaLetterJump.brs',
    'components/MediaPlaylistBatch.brs',
    'components/MediaServerArtFetch.brs',
  ].filter((file, index, all) => all.indexOf(file) === index).sort();
}
