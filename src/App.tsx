import { useEffect, useState } from 'react';
import { backend } from './app/backend';
import type { Opportunity } from './app/types';
import { daysUntil } from './app/util';
import FAQ from './components/FAQ';
import Footer from './components/Footer';
import Hero from './components/Hero';
import HowItWorks from './components/HowItWorks';
import InstallPrompt from './components/InstallPrompt';
import JourneyMap from './components/JourneyMap';
import Navbar from './components/Navbar';
import OpenNow from './components/OpenNow';
import ProgramTypes from './components/ProgramTypes';
import Sources from './components/Sources';
import Topics from './components/Topics';

/** The landing page at "/": search, where you can go from Baku, what is open, then the explanations. */
export default function App() {
  const [open, setOpen] = useState<Opportunity[] | null>(null);
  useEffect(() => {
    backend.listOpportunities().then(
      (list) => setOpen(list.filter((o) => o.published && daysUntil(o.deadline) >= 0).sort((a, b) => a.deadline.localeCompare(b.deadline))),
      (err) => {
        console.error('[landing] opportunities failed', err);
        setOpen([]);
      },
    );
  }, []);

  return (
    <div className="app-surface landing-wash">
      <Navbar />
      <main id="main">
        <Hero />
        <JourneyMap open={open} />
        <OpenNow open={open} />
        <Topics open={open} />
        <ProgramTypes />
        <HowItWorks />
        <FAQ />
        <Sources />
      </main>
      <Footer />
      <InstallPrompt />
    </div>
  );
}
