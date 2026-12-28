import { StrictMode } from 'react';
import { createRoot } from 'react-dom/client';
import '@design/tokens.css';
import '../../src/styles/app.css';
import './portal.css';
import { BrandContext } from '../../src/components/Brand';
import { applyBrand, loadBrand } from './brand';
import { PortalApp } from './PortalApp';

void loadBrand().then((ABrand) => {
  if (ABrand) applyBrand(ABrand);
  createRoot(document.getElementById('root')!).render(
    <StrictMode>
      <BrandContext.Provider value={ABrand}>
        <PortalApp />
      </BrandContext.Provider>
    </StrictMode>,
  );
});
