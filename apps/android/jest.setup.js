jest.mock('react-native-keychain', () => ({
  ACCESSIBLE: {
    WHEN_UNLOCKED_THIS_DEVICE_ONLY: 'WHEN_UNLOCKED_THIS_DEVICE_ONLY',
  },
  STORAGE_TYPE: {
    AES_GCM_NO_AUTH: 'KeystoreAESGCM_NoAuth',
  },
  getGenericPassword: jest.fn(),
  resetGenericPassword: jest.fn(),
  setGenericPassword: jest.fn(),
}));

jest.mock('react-native-svg', () => {
  const React = require('react');
  const element = name => function SvgElement(props) {
    return React.createElement(name, props, props.children);
  };

  return {
    __esModule: true,
    default: element('Svg'),
    Circle: element('Circle'),
    G: element('G'),
    Line: element('Line'),
    Path: element('Path'),
    Rect: element('Rect'),
  };
});
