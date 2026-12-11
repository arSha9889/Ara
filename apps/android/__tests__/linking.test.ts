import { appLinking } from '../src/navigation/linking';

jest.mock('react-native', () => ({
  Linking: { getInitialURL: jest.fn() },
}));

jest.mock('@react-navigation/native', () => ({
  getStateFromPath: (path: string) => path === '/u/alice' ? {
    index: 0,
    routes: [{
      name: 'MainTabs',
      state: {
        index: 0,
        routes: [{ name: 'Search', params: { profileUsername: 'alice' } }],
      },
    }],
  } : undefined,
}));

test('maps a public profile path to the Search tab with a fresh link identifier', () => {
  const getStateFromPath = appLinking.getStateFromPath;

  expect(getStateFromPath).toBeDefined();
  expect(appLinking).toMatchObject({
    prefixes: ['https://aramsg.ru'],
    config: {
      screens: {
        MainTabs: { screens: { Search: 'u/:profileUsername' } },
      },
    },
  });

  const firstState = getStateFromPath!('/u/alice', appLinking.config);
  const secondState = getStateFromPath!('/u/alice', appLinking.config);
  const firstSearch = firstState?.routes[0]?.state?.routes[0];
  const secondSearch = secondState?.routes[0]?.state?.routes[0];

  expect(firstState?.routes[0]?.name).toBe('MainTabs');
  expect(firstSearch?.name).toBe('Search');
  expect(firstSearch?.params).toMatchObject({ profileUsername: 'alice' });
  expect(secondSearch?.params).toMatchObject({ profileUsername: 'alice' });
  const firstProfileLinkId = (firstSearch?.params as { profileLinkId?: string } | undefined)?.profileLinkId;
  const secondProfileLinkId = (secondSearch?.params as { profileLinkId?: string } | undefined)?.profileLinkId;

  expect(firstProfileLinkId).not.toBe(secondProfileLinkId);
});
