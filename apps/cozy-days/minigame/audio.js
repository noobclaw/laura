// Sound effects and background music for the mini-game editions: the same synthesized notes as examples/feedback.js
// and examples/music.js (no recordings), played through the host's Web Audio context (tt/wx.createWebAudioContext).
// Any audio failure stays silent; it never interrupts play.
import { createAudioChannel } from '../src/audio-channel.js';
import { createBackgroundMusic } from '../src/background-music.js';
import { audioContext } from './platform.js';

export function createAudio({ setting, visible }) {
  const channel = createAudioChannel({ createContext: audioContext, enabled: () => setting('sorting-sound') !== 'off', visible });
  const music = createBackgroundMusic({ createContext: audioContext, enabled: () => setting('sorting-music') !== 'off', visible });
  let unlocked = false;
  return {
    // First touch: some hosts only start audio after a gesture.
    gesture() { unlocked = true; music.recover(); channel.recover(); },
    resume() { if (unlocked) { music.recover(); channel.recover(); } },
    pause() { music.stop(); channel.invalidate(); },
    refreshMusic() { if (setting('sorting-music') === 'off') music.stop(); else if (unlocked) music.recover(); },
    scene: view => music.setTheme(view === 'game' ? 'game' : view === 'events' ? 'events' : 'home'),
    sound(kind, material = 'soft', pitch = 1) {
      channel.play((audio, master) => {
        const hard = /metal|glass/.test(material);
        const notes = kind === 'win' ? [523, 659, 784, 1047] : kind === 'combo' ? [523, 659, 784] : kind === 'box' ? [392, 587, 784] : kind === 'blocked' ? [185, 155] : kind === 'tool' ? [440, 880] : [kind === 'pickup' ? (hard ? 920 : 620) : 520];
        notes.forEach((frequency, index) => {
          const at = audio.currentTime + index * 0.065, osc = audio.createOscillator(), gain = audio.createGain();
          osc.type = kind === 'blocked' ? 'triangle' : 'sine';
          osc.frequency.setValueAtTime(frequency * pitch, at);
          osc.frequency.exponentialRampToValueAtTime(frequency * pitch * (kind === 'pickup' ? 1.14 : 0.96), at + 0.12);
          gain.gain.setValueAtTime(0, at);
          gain.gain.linearRampToValueAtTime(kind === 'tap' ? 0.025 : 0.065, at + 0.005);
          gain.gain.exponentialRampToValueAtTime(0.0001, at + (hard ? 0.22 : 0.15));
          osc.connect(gain); gain.connect(master); osc.start(at); osc.stop(at + 0.24);
        });
      });
    },
  };
}
