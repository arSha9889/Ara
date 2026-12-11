import { getStateFromPath, type LinkingOptions } from '@react-navigation/native';
import { Linking } from 'react-native';

import type { RootStackParamList } from './AppNavigator';
import { consumePendingProfileLink } from './pendingProfileLink';

let nextProfileLinkId = 0;

function profileLinkState(path: string) {
  const state = getStateFromPath<RootStackParamList>(path, appLinking.config);
  const mainTabsRoute = state?.routes.find(route => route.name === 'MainTabs');
  const mainTabsState = mainTabsRoute?.state;
  const searchRoute = mainTabsState?.routes.find(route => route.name === 'Search');
  const profileUsername = (searchRoute?.params as { profileUsername?: unknown } | undefined)?.profileUsername;

  if (typeof profileUsername !== 'string' || !mainTabsRoute || !mainTabsState || !searchRoute || !state) {
    return state;
  }

  const profileLinkId = String(++nextProfileLinkId);

  return {
    ...state,
    routes: state.routes.map(route => route === mainTabsRoute ? {
      ...route,
      state: {
        ...mainTabsState,
        routes: mainTabsState.routes.map(childRoute => childRoute === searchRoute ? {
          ...childRoute,
          params: {
            ...childRoute.params,
            profileLinkId,
          },
        } : childRoute),
      },
    } : route),
  };
}

export const appLinking: LinkingOptions<RootStackParamList> = {
  prefixes: ['https://aramsg.ru'],
  config: {
    screens: {
      MainTabs: {
        screens: {
          Search: 'u/:profileUsername',
        },
      },
    },
  },
  getInitialURL: async () => consumePendingProfileLink() ?? Linking.getInitialURL(),
  getStateFromPath: profileLinkState,
};
