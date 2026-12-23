import { BookOpen, Dumbbell, GraduationCap, HandHeart, HeartPulse, Landmark, Laptop, Leaf, MessagesSquare, Palette, Scale, Shapes, Sprout, Users, UsersRound, type LucideIcon } from 'lucide-react';
import type { InterestId } from '../app/taxonomy';
import type { Kind } from '../app/types';

// One hue per kind of programme and per topic. Used through the `tint` and `hue`
// classes (index.css), which mix it with the surface, so dark mode needs no second set.
export const KIND_LOOK: Record<Kind, { color: string; Icon: LucideIcon }> = {
  youth_exchange: { color: '#e0590a', Icon: UsersRound },
  training: { color: '#006ce4', Icon: GraduationCap },
  volunteering: { color: '#008234', Icon: HandHeart },
  seminar: { color: '#7a45d6', Icon: MessagesSquare },
  online: { color: '#0a84a8', Icon: Laptop },
  other: { color: '#b06f00', Icon: Shapes },
};

export const TOPIC_LOOK: Record<InterestId, { color: string; Icon: LucideIcon }> = {
  environment: { color: '#008234', Icon: Leaf },
  education: { color: '#006ce4', Icon: BookOpen },
  human_rights: { color: '#b06f00', Icon: Scale },
  culture_arts: { color: '#c2347c', Icon: Palette },
  sports: { color: '#e0590a', Icon: Dumbbell },
  digital: { color: '#0a84a8', Icon: Laptop },
  inclusion: { color: '#7a45d6', Icon: Users },
  health: { color: '#d4111e', Icon: HeartPulse },
  entrepreneurship: { color: '#5f7d00', Icon: Sprout },
  peace: { color: '#003b95', Icon: Landmark },
};

export const hueStyle = (color: string) => ({ '--k': color }) as React.CSSProperties;
