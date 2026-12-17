import type { Auth } from './auth.js';

type Session = NonNullable<Awaited<ReturnType<Auth['api']['getSession']>>>;

export interface AppEnv {
  Variables: {
    user: Session['user'];
    session: Session['session'];
  };
}
