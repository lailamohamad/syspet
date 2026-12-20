// SysPet - the faces and personality.
//
// !!! PLACEHOLDERS: replace these with YOUR creature !!!
// The brief says: every member draws at least one of the seven faces, the creature must be
// unique (register it with your TA in Stage 1), and the README says who drew which face.
// A face can be one line or several lines (use \n). Keep it ASCII.

const CREATURE = {
  name: "Pet",                        // TODO: your creature's name
  // TODO: personality habit from DESIGN.md (C), e.g. "sneezes when the network is busy".
  // habit(status) returns a short extra sentence, or "" when the habit does not apply.
  habit: (s) => (s.net_kbps > 500 ? "*achoo!* so much network traffic" : ""),
};

const MOODS = {
  happy:    { face: "(^_^)",   says: "I feel great! nothing is burning",       drawnBy: "TODO" },
  tired:    { face: "(-_-)z",  says: "the CPU is working so hard...",          drawnBy: "TODO" },
  hungry:   { face: "(o_o)~",  says: "feed me disk space, I'm starving",       drawnBy: "TODO" },
  feverish: { face: "(>_<)",   says: "I'm burning up!",                        drawnBy: "TODO" },
  scared:   { face: "(O_O)!",  says: "something suspicious just happened!",    drawnBy: "TODO" },
  worried:  { face: "(._.)?",  says: "I have a bad feeling about the next 30 minutes", drawnBy: "TODO" },
  sleeping: { face: "(u_u)",   says: "zzz... nothing to do...",                drawnBy: "TODO" },
};
