#ifndef LF_EMITTERS
#define LF_EMITTERS
// Keep reserve candidates behind the primary lights. A closed door can hide
// every top-ranked emitter while leaving a weaker light on this side visible.
const int SOURCE_SLOTS=8;
// The first eight are a cache, not the population limit. Each receiver
// tile can reference 7^3 source tiles, each with 64 individually indexed cells.
const int LIGHT_WORDS=11;
// The last six columns store 16^3-cell scene signatures. Address only
// regions intersecting the receiver's finite light range.
ivec3 signatureAt(ivec3 t){return ivec3(574+t.x,t.yz);}
ivec3 clusterAt(ivec3 t,int i){return ivec3(224+11*t.x+i,t.yz);}
ivec3 membersAt(ivec3 t,int i){return ivec3(499+2*t.x+i,t.yz);}
ivec3 spillAt(ivec3 t){return ivec3(549+t.x,t.yz);}
const ivec3 TILES=ivec3(25,17,25);
const float SOURCE_RANGE=11.;
ivec3 tileShift(){return ivec3(mod(floor(cameraPosition),4.));}
ivec3 lightTile(ivec3 c){return (c+tileShift())/4;}
ivec3 slotAt(ivec3 tile,int i){return ivec3(tile.x*SOURCE_SLOTS+i,tile.yz);}
uint sourceIndex(ivec3 c){return uint(c.x+96*(c.y+64*c.z));}
ivec3 fromIndex(uint b){uint a=b&1048575u;return ivec3(a%96u,(a/96u)%64u,a/6144u);}
float lightFalloff(float d2){float r=sat(1.-d2/(SOURCE_RANGE*SOURCE_RANGE));return 8.8*r*r/(d2+.63);}
#endif
