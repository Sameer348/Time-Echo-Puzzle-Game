import '../../models/level_data.dart';
import 'level_builder.dart';

typedef _Rooms = void Function(LevelBuilder b);

class WorldInfo {
  const WorldInfo(this.name, this.tagline);
  final String name, tagline;
}

const worlds = [
  WorldInfo('The Beginning', 'Move, jump, and meet your first Echo.'),
  WorldInfo('Forgotten Chambers', 'Levers, drifting stones and doors that will not wait.'),
  WorldInfo('The Time Lab', 'Lasers, portals and switches that need many hands.'),
  WorldInfo('Broken Timeline', 'Stack, split and chain your past selves.'),
  WorldInfo('The Final Paradox', 'Everything at once. Trust your Echoes.'),
];

const perWorld = 20;
const totalLevels = 100;

/// All 100 levels, hand-composed from the rooms in [LevelBuilder].
/// Built once on first use (pure Dart, a few milliseconds).
final List<LevelData> levels = _build();

List<LevelData> _build() {
  final specs = <(String, String, _Rooms)>[
    // ---------------------------------------------------- World 1
    ('First Steps', 'Hold ◀ ▶ to move. Reach the glowing exit.', (b) => b..run(4)..up(1)..run(3)..down(1)),
    ('Leap of Faith', 'Tap JUMP to leap over the spike pits.', (b) => b..run(2)..gap(2)..run(2)..gap(2)),
    ('Higher Ground', 'Jump-through ledges let you climb from below.', (b) => b..ledgeClimb()..down(4)..up(2)..down(2)),
    ('Needle Floor', 'Hold JUMP longer to jump farther.', (b) => b..spikes(2)..run(1)..gap(3)..spikes(3)),
    ('First Echo', 'Stand on the plate, then press REWIND. Your Echo holds it while you walk through.', (b) => b..plateDoor()),
    ('Hold the Door', 'An Echo stays where its take ended.', (b) => b..run(2)..gap(2)..plateDoor(dist: 4)),
    ('Up and Over', 'Record, rewind, cooperate.', (b) => b..up(2)..plateDoor()..spikes(2)),
    ('Echo Ladder', 'Too tall? End a take at the wall, rewind, and jump on your Echo\'s head.', (b) => b..echoStep()),
    ('Long Walk', 'The door is far from its plate.', (b) => b..plateDoor(dist: 6)..gap(2)),
    ('Stepping Stone', 'Your past self makes a fine step.', (b) => b..gap(2)..echoStep()..down(3)),
    ('Hidden Way', 'Not every wall is solid.', (b) => b..hidden()..gap(2)),
    ('Two Doors', 'Each door needs its own Echo. You have two.', (b) => b..plateDoor()..run(1)..plateDoor()),
    ('Spiked Climb', 'Mind the spikes on the way to the wall.', (b) => b..spikes(2)..echoStep()..gap(2)..down(3)),
    ('Pit Stop', 'Hold the door, then clear the pit.', (b) => b..plateDoor()..gap(3)..up(1)..down(1)),
    ('Over the Wall', 'Climb, then drop.', (b) => b..up(1)..echoStep()..spikes(2)..down(4)),
    ('Secret Switch', 'Some plates hide behind false walls.', (b) => b..hidden()..plateDoor(dist: 4)),
    ('Echo Bridge', 'Cross, climb, cross again.', (b) => b..gap(3)..echoStep()..down(3)..gap(2)),
    ('Doorkeeper', 'One Echo for the door, one for the wall.', (b) => b..spikes(1)..plateDoor()..echoStep()..down(3)),
    ('Climb Twice', 'Two walls, two Echoes.', (b) => b..echoStep()..down(3)..echoStep()..down(3)),
    ('The First Loop', 'Everything you have learned.', (b) => b..plateDoor()..gap(2)..echoStep()..spikes(2)..down(3)),
    // ---------------------------------------------------- World 2
    ('Rusted Lever', 'Press USE at a lever to toggle it.', (b) => b..leverDoor()),
    ('Lever Row', 'Levers stay where you leave them.', (b) => b..leverDoor()..gap(2)..leverDoor()),
    ('Drifting Stone', 'Wait for the platform, then ride it across.', (b) => b..moverGap(6)),
    ('Ferry', 'Patience over the spikes.', (b) => b..run(1)..moverGap(7)..spikes(2)),
    ('Quick Feet', 'Some plates hold a gate only for a moment. Run!', (b) => b..timedGate()),
    ('Hurdle Sprint', 'Jump the spike without slowing down.', (b) => b..timedGate(dist: 7, hazard: true)),
    ('Heavy Crate', 'Push crates onto plates. They stay put.', (b) => b..boxPlate()),
    ('Crate Stairs', 'A crate against the wall is a step.', (b) => b..boxStep()),
    ('Lever and Echo', 'This door wants a plate and a lever.', (b) => b..leverPlate()),
    ('Ferry and Door', 'Ride, then hold.', (b) => b..moverGap(6)..plateDoor()),
    ('Out of Order', 'The plate opens one door and seals the barrier before it. Make your Echo wait before stepping on.', (b) => b..swapBarrier()),
    ('Crate Run', 'Crate first, then sprint.', (b) => b..boxPlate()..timedGate()),
    ('Lever Climb', 'Pull, climb, drop.', (b) => b..leverDoor()..echoStep()..down(3)),
    ('Late Arrival', 'Timing is everything.', (b) => b..up(1)..swapBarrier()..down(1)),
    ('Double Ferry', 'Two crossings, two rhythms.', (b) => b..moverGap(6)..run(1)..moverGap(8)),
    ('Crate and Ferry', 'Climb with the crate, then ride.', (b) => b..boxStep()..down(3)..moverGap(6)),
    ('Gatekeeper', 'A quick gate, then a patient one.', (b) => b..timedGate(dist: 5)..plateDoor()),
    ('Sliding Halls', 'Plate, lever, platform.', (b) => b..leverPlate()..moverGap(7)),
    ('Waiting Game', 'Wait, then hurry.', (b) => b..swapBarrier()..timedGate(dist: 6, hazard: true)),
    ('Chamber Heart', 'Crate, timing and a climb.', (b) => b..boxPlate()..swapBarrier()..echoStep()..down(3)),
    // ---------------------------------------------------- World 3
    ('Laser Curtain', 'An Echo on the plate switches the laser off.', (b) => b..laserPlate()),
    ('Blink', 'Lasers blink. Cross while they are dark.', (b) => b..pulseLasers(2)),
    ('Strobe Hall', 'Each laser keeps its own rhythm.', (b) => b..pulseLasers(4)),
    ('Shield Crate', 'Lasers cannot pass through crates. Push it ahead of you.', (b) => b..boxShield(7)),
    ('Two Keys', 'Both plates must be held at the same time.', (b) => b..doublePlate()),
    ('Crate Partner', 'An Echo on one plate, a crate on the other.', (b) => b..plateAndBox()),
    ('Phase Gate', 'Step into a portal to blink through walls.', (b) => b..portalWall()),
    ('Lab Rat', 'Switch one laser off, dodge the rest.', (b) => b..laserPlate()..pulseLasers(2)),
    ('Strobe Climb', 'Dodge, then climb.', (b) => b..pulseLasers(2)..echoStep()..down(3)),
    ('Shielded Ascent', 'Keep the crate between you and the beam.', (b) => b..boxShield(8)..run(1)..down(2)),
    ('Lockstep', 'Two Echoes, two plates, one door.', (b) => b..doublePlate()..gap(2)),
    ('Portal Lab', 'Through the wall, past the curtain.', (b) => b..portalWall()..laserPlate()),
    ('Laser Lever', 'A plate, a lever, a laser.', (b) => b..leverPlate()..laserPlate()),
    ('Partners in Time', 'Crate and Echo, then rhythm.', (b) => b..plateAndBox()..pulseLasers(2)),
    ('Curtain Call', 'A far plate and a quick gate.', (b) => b..laserPlate(dist: 5)..timedGate()),
    ('Mirror Walk', 'Portal, then two plates.', (b) => b..portalWall()..doublePlate()),
    ('Overclock', 'Faster lasers, then a high wall.', (b) => b..pulseLasers(3, period: 90, on: 45)..ledgeClimb()..down(4)),
    ('Prism', 'Shield, then switch.', (b) => b..boxShield(6)..laserPlate()),
    ('Containment', 'Curtain, wall, strobe.', (b) => b..laserPlate()..echoStep()..down(3)..pulseLasers(2)),
    ('Lab Core', 'Every trick in the lab.', (b) => b..doublePlate()..boxShield(7)..laserPlate()),
    // ---------------------------------------------------- World 4
    ('Tower of Me', 'Two Echoes stacked reach twice as high.', (b) => b..echoTower()),
    ('Lift Off', 'Board the lift first: your Echo must wait before it steps on the plate.', (b) => b..elevator()),
    ('Hidden Room', 'Drop into the pit portal to find the plate. Jump over it later.', (b) => b..portalRoom()),
    ('Triple Lock', 'Three Echoes, three plates.', (b) => b..doublePlate()..plateDoor()),
    ('Tower Run', 'Pit, then a tower.', (b) => b..gap(2)..echoTower()..down(4)),
    ('Lift and Leap', 'Up, down, across.', (b) => b..elevator()..down(5)..gap(2)),
    ('Secret Lab', 'Hidden plate, laser curtain.', (b) => b..portalRoom()..laserPlate()),
    ('Echo Chain', 'One Echo per door.', (b) => b..plateDoor()..plateDoor()..plateDoor()),
    ('Broken Lift', 'Lift up, climb down, climb up.', (b) => b..elevator()..down(5)..echoStep()..down(3)),
    ('Hidden Tower', 'Behind the false wall, a tall one.', (b) => b..hidden()..echoTower()..down(4)),
    ('Paradox Door', 'A late Echo, then two on time.', (b) => b..swapBarrier()..doublePlate()),
    ('Room Service', 'The plate is upstairs. So is the wall.', (b) => b..portalRoom()..echoStep()..down(3)),
    ('Sky Lift', 'Tower, then lift.', (b) => b..echoTower()..down(4)..elevator()..down(5)),
    ('Shifting Lab', 'Plate, lever, lift.', (b) => b..leverPlate()..elevator()..down(5)),
    ('Two Rooms', 'Two hidden rooms, two Echoes.', (b) => b..portalRoom()..run(1)..portalRoom()),
    ('Timeline Fork', 'Four Echoes: two hold, two stack.', (b) => b..doublePlate()..echoTower()..down(4)),
    ('Lost Hours', 'Wait in time, then vanish.', (b) => b..swapBarrier()..portalRoom()),
    ('Crate Tower', 'A crate step, then an Echo tower.', (b) => b..boxStep()..down(3)..echoTower()..down(4)),
    ('Collapse', 'Lift, curtain, strobe.', (b) => b..elevator()..down(5)..laserPlate()..pulseLasers(2)),
    ('Broken Clock', 'Hidden plate, two plates, one wall.', (b) => b..portalRoom()..doublePlate()..echoStep()..down(3)),
    // ---------------------------------------------------- World 5
    ('Paradox Gate', 'A late Echo and a tower.', (b) => b..swapBarrier()..echoTower()..down(4)),
    ('All Hands', 'Two plates, then a crate and a plate.', (b) => b..doublePlate()..plateAndBox()),
    ('Lab Ferry', 'Ride, switch, shield.', (b) => b..moverGap(7)..laserPlate()..boxShield(6)..down(2)),
    ('Echo Lift', 'Lift, then two keys.', (b) => b..elevator()..down(5)..doublePlate()),
    ('Quiet Room', 'False wall, hidden room, quick gate.', (b) => b..hidden()..portalRoom()..timedGate(dist: 6, hazard: true)),
    ('Sentinels', 'Strobes, a lever and a wall.', (b) => b..pulseLasers(3)..leverPlate()..echoStep()..down(3)),
    ('Clockwork', 'Run, ride, wait.', (b) => b..timedGate()..moverGap(6)..swapBarrier()),
    ('Five Minutes Ago', 'Four Echoes on four plates.', (b) => b..plateDoor()..laserPlate()..doublePlate()),
    ('The Long Way', 'Crate, ferry, hidden room.', (b) => b..boxStep()..down(3)..moverGap(6)..portalRoom()),
    ('Recursion', 'Two towers. Four of you.', (b) => b..echoTower()..down(4)..echoTower()..down(4)),
    ('Parallel', 'Portal, two keys, a late Echo.', (b) => b..portalWall()..doublePlate()..swapBarrier()),
    ('Fault Line', 'Pit, lift, shield.', (b) => b..gap(3)..elevator()..down(5)..boxShield(7)..down(2)),
    ('Many Hands', 'Door, crate, lever.', (b) => b..plateDoor()..plateAndBox()..leverPlate()),
    ('Undertow', 'Ferry, strobes, ledge and wall.', (b) => b..moverGap(8)..pulseLasers(3)..ledgeClimb()..down(4)..echoStep()..down(3)),
    ('Echo Storm', 'Three curtains and a wall.', (b) => b..laserPlate()..laserPlate()..laserPlate()..echoStep()..down(3)),
    ('Event Horizon', 'Hidden room, lift, tower.', (b) => b..portalRoom()..elevator()..down(5)..echoTower()..down(4)),
    ('Causality', 'Late Echo, lever, sprint.', (b) => b..swapBarrier()..leverPlate()..timedGate(dist: 7, hazard: true)),
    ('Overlap', 'Two keys, a shield, a tower.', (b) => b..doublePlate()..boxShield(7)..down(2)..echoTower()..down(4)),
    ('Last Light', 'False wall, strobes, hidden room, lift.', (b) => b..hidden()..pulseLasers(3)..portalRoom()..elevator()..down(5)),
    ('The Final Paradox', 'Six Echoes. One you.', (b) => b
      ..plateDoor()..swapBarrier()..echoTower()..down(4)..laserPlate()..elevator()..down(5)..boxShield(6)..down(2)),
  ];
  assert(specs.length == totalLevels);
  return [
    for (var i = 0; i < specs.length; i++)
      (LevelBuilder(i + 1, specs[i].$1, specs[i].$2)..run(2)..apply(specs[i].$3)).build(),
  ];
}

extension on LevelBuilder {
  void apply(_Rooms r) => r(this);
}
