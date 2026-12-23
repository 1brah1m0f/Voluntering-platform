import { useEffect, useState } from 'react';
import { backend } from './app/backend';
import type { Opportunity } from './app/types';
import { daysUntil } from './app/util';
import FAQ from './components/FAQ';
import Footer from './components/Footer';
import Hero from './components/Hero';
import HowItWorks from './components/HowItWorks';
import InstallPrompt from './components/InstallPrompt';
import Navbar from './components/Navbar';
import OpenNow from './components/OpenNow';
import ProgramTypes from './components/ProgramTypes';
import Sources from './components/Sources';

/** The landing page at "/": search first, then what is really open, then the explanations. */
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
    <>
      <Navbar />
      <main id="main">
        <Hero />
        <OpenNow open={open} />
        <ProgramTypes />
        <HowItWorks />
        <FAQ />
        <Sources />
      </main>
      <Footer />
      <InstallPrompt />
    </>
  );
}
