import { BookOpen, Dumbbell, GraduationCap, HandHeart, HeartPulse, Landmark, Laptop, Leaf, MessagesSquare, Palette, Scale, Shapes, Sprout, Users, UsersRound, type LucideIcon } from 'lucide-react';
import type { InterestId } from '../app/taxonomy';
import type { Kind } from '../app/types';

// One hue per kind of programme and per topic. Used through the `tint` and `hue`
// classes (index.css), which mix it with the surface, so dark mode needs no second set.
export const KIND_LOOK: Record<Kind, { color: string; Icon: LucideIcon }> = {
  youth_exchange: { color: '#ea5540', Icon: UsersRound },
  training: { color: '#3f6fe0', Icon: GraduationCap },
  volunteering: { color: '#25915f', Icon: HandHeart },
  seminar: { color: '#8453d0', Icon: MessagesSquare },
  online: { color: '#0f8fb3', Icon: Laptop },
  other: { color: '#b87a0a', Icon: Shapes },
};

export const TOPIC_LOOK: Record<InterestId, { color: string; Icon: LucideIcon }> = {
  environment: { color: '#25915f', Icon: Leaf },
  education: { color: '#3f6fe0', Icon: BookOpen },
  human_rights: { color: '#b87a0a', Icon: Scale },
  culture_arts: { color: '#c83f86', Icon: Palette },
  sports: { color: '#ea5540', Icon: Dumbbell },
  digital: { color: '#0f8fb3', Icon: Laptop },
  inclusion: { color: '#8453d0', Icon: Users },
  health: { color: '#d8413f', Icon: HeartPulse },
  entrepreneurship: { color: '#6d8a12', Icon: Sprout },
  peace: { color: '#0b7f86', Icon: Landmark },
};

export const hueStyle = (color: string) => ({ '--k': color }) as React.CSSProperties;
