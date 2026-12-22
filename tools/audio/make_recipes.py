"""Recipes for generate_sfx.py. Usage: python make_recipes.py > recipes.json"""
import json
R = {}


def hits(cue, look, sound, n=5, seeds=(1, 2), **extra):
    """n separate, identical events: every one is a usable variation."""
    word = {2: 'Two', 3: 'Three', 4: 'Four', 5: 'Five'}[n]
    R[cue] = dict(look=f'Realistic footage. {look}', sound=f'{word} separate sounds with total silence between them: {sound}', seeds=list(seeds), **extra)


def sting(cue, look, music, seeds=(1, 2, 3)):
    R[cue] = dict(look=look, sound='No sound effects, only the music.', music=music, seeds=list(seeds), space='Clean recording, no speech, no voices.')


# Weapons and impacts
hits('zap', 'Two copper electrodes in a dark workshop; once per second a bright blue arc snaps between them.', 'a sharp crackling high-voltage arc snap, a third of a second long.')
hits('bullet_hit', 'A heavy bullet strikes a hanging slab of meat wrapped in denim, once per second.', 'a short, wet, punchy bullet impact into flesh and cloth, a dull smack with a crisp front edge.')
hits('metal_hit', 'A bullet strikes a thick steel riot shield bolted to a stand, once per second.', 'a hard bright metallic bullet clank on thick steel plate, very short ring.')
hits('laser_hit', 'A red-hot soldering iron is stabbed into wet leather, once per second, with a puff of steam.', 'a very short searing sizzle with a sharp crack at the front, like flesh branded by a hot iron.')
hits('crit_hit', 'A steel hammer breaks a thick bone on an anvil, once per second.', 'a crisp loud bone crack with a bright metallic ring, very short.')
hits('beam_contact', 'A thick steak is pressed onto a white-hot iron plate and keeps searing.', 'one continuous, steady, loud fierce sizzle of searing meat with constant crackling, never stopping.', n=2, seeds=(1, 2))
R['beam_contact']['sound'] = 'One continuous, steady, fierce sizzle of searing meat with dense crackling at constant volume for the whole clip.'
R['beam_contact']['space'] = 'Close-miked, dry, no voices.'
hits('ricochet', 'A bullet glances off a boulder and whines away, once per second.', 'a bullet ricochet: a sharp crack then a falling whine that fades away.', n=4)
hits('blade', 'A spring-loaded launcher flings a spinning razor blade past the camera, once per second.', 'a fast thin metallic blade whoosh, a steel shing followed by a slicing flutter of air, very short.')
hits('knife', 'A combat knife is thrust quickly through the air in front of the camera, once per second.', 'a very quick tight knife swish with a faint steel ring.')
hits('whip', 'A long leather bullwhip is cracked in an empty barn, once per second.', 'a quick air swoosh ending in one very loud sharp whip crack.', n=4)
hits('gun_pistol', 'A black steel pistol in a clamp on an outdoor shooting range fires once per second.', 'a single close, loud, punchy pistol gunshot with a sharp crack, a solid low thump and a short outdoor tail.')
hits('gun_rifle', 'A bolt-action hunting rifle in a clamp on an open range fires three times, well apart.', 'one single huge high-powered rifle shot with a cracking front, heavy body and short tail.', n=3)
hits('gun_blunder', 'A sawn-off shotgun in a clamp on an open range fires three times, well apart.', 'one single massive shotgun blast, wide and booming with a gritty low end and short tail.', n=3)
hits('gun_repeater', 'A small submachine gun in a clamp fires one single round per second.', 'a light, tight, snappy small-calibre gunshot, very short, with a mechanical bolt clack.')
hits('ebul', 'A police service revolver fires in a street behind a wall, one shot per second.', 'a single snappy police handgun shot heard from ten metres away, short.')
hits('bul', 'A small brass slug is fired by a pneumatic launcher, once per second.', 'a short pneumatic pop with a metallic mechanism clunk.')
hits('boom', 'A chemical flask detonates on a concrete floor three times, well apart, each a brief flash and a burst of smoke.', 'one short punchy explosion: a hard crack, a deep bass thump and a brief shower of debris, all finished within one second.', n=3)
hits('capshot', 'A huge laboratory capacitor bank discharges into a metal rod three times, well apart.', 'one massive electrical discharge: a thunderous crack, a deep thump and crackling sparks dying away within a second.', n=3)
# Body and melee
hits('hurt', 'A gloved fist punches a heavy leather bag, once per second.', 'a heavy meaty body blow, a short low thump with a leathery slap.')
hits('punch', 'A big mechanical piston arm slams into a padded dummy, once per second.', 'a powerful pneumatic punch: a quick hiss of air and a massive heavy thud.')
hits('thud', 'A heavy sandbag drops onto a wooden stage, once per second.', 'a solid blunt body thud, short and low.')
hits('kick', 'A boot kicks a big block of ice, once per second.', 'a hard boot kick against solid ice, a dense knock with a small icy crack.')
hits('slam', 'A one-ton steel weight drops onto a concrete floor three times, well apart.', 'one colossal ground slam: a deep floor-shaking bass impact with cracking concrete and falling grit.', n=3)
hits('moon', 'A huge boulder crashes into the ground three times, well apart, throwing dirt.', 'one enormous meteor impact, a deep rumbling crash with rock debris.', n=3)
hits('break', 'A wooden crate is smashed by a sledgehammer, once per second.', 'a wooden crate smashing apart, sharp splintering cracks.')
hits('squish', 'A ripe tomato is stamped flat by a boot, once per second.', 'a juicy wet squelching splat, short.')
hits('melt', 'A bubbling vat of green acid swallows a chunk of metal three times, well apart.', 'one burst of thick acid bubbling and fizzing violently with a wet gurgling collapse, one second long.', n=3)
# Powers and movement
hits('frz', 'Liquid nitrogen flash-freezes a wet cloth, once per second, ice crystals racing over it.', 'a quick icy crackle: a cold gas hiss with ice crystals snapping and freezing solid.')
hits('shard', 'A pane of thin glass-like ice shatters on stone, once per second.', 'a bright brittle shatter of ice shards scattering.')
hits('blink', 'A ball of violet plasma pops out of existence between two electrodes, once per second.', 'a quick science fiction teleport: a reversed air suck, an electric crackle and a soft pop.')
hits('shrink', 'A big slide whistle toy next to a deflating rubber balloon, once per second.', 'a comical falling slide-whistle pitch drop mixed with a rubbery squeak.', n=4)
hits('mind', 'A spinning black and white hypnotic spiral disc in a dark laboratory with a glowing theremin, three times.', 'one eerie wobbling theremin note rising upward, hypnotic, one second long.', n=3)
hits('nova', 'A Tesla coil releases a ring of energy three times, well apart, dust blowing outward.', 'one expanding energy shockwave: a deep electrical whoomp swelling and rushing outward, one second long.', n=3)
hits('charge', 'An electric turbine spins up quickly three times, well apart.', 'one short aggressive power-up: an electric motor whine rising fast in pitch with a growl, under one second.', n=3)
hits('leap', 'A heavy canvas cape is snapped hard through the air three times, well apart.', 'one big powerful jump whoosh: a burst of air with a fluttering cape.', n=3)
hits('throw', 'A hand hurls a glass flask past the camera, once per second.', 'a quick soft throwing whoosh through the air, short.')
hits('disguise_poof', 'A stage magician sets off a small smoke bomb, once per second.', 'a soft puffy magic smoke poof with a flutter of cloth, short.')
hits('hum', 'A steel grappling hook clamps onto an iron girder, once per second.', 'a tight metallic grapple clunk with a chain rattle, short.')
hits('raz', 'A compressed-air harpoon launcher fires a hook on a steel cable, once per second.', 'a pneumatic launch thunk followed by a fast zipping cable.')
hits('eyelaser', 'An industrial plasma cutter burns a continuous white-hot beam across a steel wall.', '', n=2)
R['eyelaser']['sound'] = 'Two separate long bursts, each a fierce roaring electric plasma beam that ignites with a snap and buzzes steadily for one second.'
# Bosses and scenery
hits('bosskill', 'A giant machine full of electronics explodes in a chain of blasts, then collapses.', '', n=2, seeds=(1, 2, 3))
R['bosskill']['sound'] = 'One enormous final explosion with a gigantic bass impact, electrical sparks, collapsing metal and debris raining down for two seconds, then silence.'
hits('vault', 'A massive round steel bank vault door unlocks and swings open.', '', n=2, seeds=(1, 2, 3))
R['vault']['sound'] = 'Heavy steel bolts slam back with a huge metallic clunk, then a massive vault door groans open on its hinges, then silence.'
hits('siren', 'A police car with flashing lights in an empty street gives one short siren whoop.', '', n=2, seeds=(1, 2, 3))
R['siren']['sound'] = 'Two short police siren whoops, clean and close, each about one second long, with silence between them.'
# Pickups and menus
hits('pick', 'A small steel gear is dropped into a metal tin, once per second.', 'a tiny crisp metallic tick-clink, very short.')
hits('cash', 'A few coins are dropped onto a wooden table, once per second.', 'a short bright coin clink.')
hits('crate', 'A latch pops open on a small metal supply case, once per second, and it opens.', 'a satisfying case-opening: a crisp double latch click with a light metallic chime.')
hits('buy1', 'An antique brass cash register is rung up, its drawer springing open, three times, well apart.', 'one cash register ka-ching: mechanical keys, a bright bell and the drawer sliding open.', n=3)
hits('reroll', 'Two dice are rolled across a wooden table, four times.', 'a quick rattle of dice tumbling on wood, half a second.', n=4)
hits('ui', 'A finger flicks a tiny toggle switch on an old laboratory console, once per second.', 'one tiny soft crisp toggle switch tick, extremely short.')
hits('select', 'A finger presses a big chunky button on an old laboratory console, once per second.', 'one solid satisfying mechanical button clack, short.')
hits('capclick', 'An electrical relay snaps shut on a circuit board, once per second.', 'one crisp loud relay click, extremely short.')
# Stings
LAB = 'A dark gothic laboratory with glowing green tubes and a giant switch. '
sting('clear1', LAB + 'Lights flick on.', 'One very short triumphant mischievous fanfare lasting two seconds: plucked strings and brass in a rising three-note phrase ending on a tubular bell, then silence.')
sting('win', LAB + 'Lightning strikes triumphantly outside the window.', 'A short triumphant villain victory sting lasting three seconds: pipe organ and brass rising to one grand major chord with a timpani hit, then silence.')
sting('lose', LAB + 'The lights go out one by one.', 'A short defeat sting lasting three seconds: low brass and cello sliding down in a minor key to one dull timpani thud, then silence.')
sting('logo', 'A plain black screen with one spotlight switching on.', 'One dramatic short orchestral hit: a huge timpani and brass stab with a cymbal, ringing out over two seconds, then silence.')
sting('key', 'A golden key glints in a spotlight on black velvet.', 'One very short bright magical glockenspiel and celesta sparkle rising upward, one second long, then silence.')
sting('gotkey', 'A golden key turns in a lock and golden light pours out.', 'One very short triumphant phrase lasting one and a half seconds: glockenspiel, plucked strings and a small brass chord rising, then silence.')
print(json.dumps(R, indent=1))
