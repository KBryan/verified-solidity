import { spawnSync } from 'child_process';
import { readFileSync } from 'fs';
import {
  ConfigurationTarget,
  window,
  workspace,
  WorkspaceConfiguration
} from 'vscode';

import CHECK_VERSION_COMPARE_JSON_USING
  from './checkVersionCompareJson';
import UPDATE_USING from './update';
import VERSION_COMPARE_JSON_USING
  from './spawnVersionCompareJson';

const OUTPUT_CHANNEL = window.createOutputChannel(
  'Reach update status'
);

const HIDE_NOTIFICATION_TEXT = 'Hide Reach update messages';

/**
 * @returns {number} `1` if Docker is **not** running.
 */
 const DOCKER_IS_NOT_RUNNING = (): number => spawnSync(
  'docker', [ '--version' ]
).status;

const HANDLE_HIDE_REQUEST = (
  response: string,
  thisExtensionsSettings: WorkspaceConfiguration
): string => {
  if (response === HIDE_NOTIFICATION_TEXT)
    thisExtensionsSettings.update(
      'showUpdateNotifications',
      false,
      ConfigurationTarget.Global
    );

  return response;
};

/**
 * `version-compare` also exits with 60 when only the `reach`
 * script differs from the latest one, which this extension
 * doesn't update.
 */
const IMAGES_ARE_OUT_OF_DATE = (
  { dockerH }: VersionCompareJson
): boolean => {
  const { newDigest, newTag } =
    JSON.parse(readFileSync(dockerH, 'utf8'));

  return newDigest.length > 0 || newTag.length > 0;
};

/**
 * Offers to update Reach's Docker images.
 * @param requested whether the user asked for this check,
 * and so should hear its result either way
 */
export default async (
  pathToScript: string,
  requested: boolean = false
): Promise<string | void> => {
  const thisExtensionsSettings =
    workspace.getConfiguration('reachide');

  console.debug(thisExtensionsSettings);

  const showUpdateNotifications =
    thisExtensionsSettings.get(
      'showUpdateNotifications'
    ) as boolean;

  console.debug(
    'showUpdateNotifications is',
    showUpdateNotifications
  );

  // Respect the user's preferences.
  if (showUpdateNotifications === false && !requested) return;

  OUTPUT_CHANNEL.appendLine(
    'Starting update check using'
  );
  OUTPUT_CHANNEL.appendLine(pathToScript);
  OUTPUT_CHANNEL.appendLine(`at ${
      new Date().toLocaleTimeString()
    }.\n`
  );

  if (DOCKER_IS_NOT_RUNNING())
    return await window.showInformationMessage(
      'Failed to check for Reach updates: ' +
      'Docker doesn\'t appear to be running. ' +
      'Start it, and then reload this window if ' +
      'you would like to check for Reach updates.',
      HIDE_NOTIFICATION_TEXT, 'Close (Esc)'
    ).then(response => HANDLE_HIDE_REQUEST(
      response,
      thisExtensionsSettings
    ));

  OUTPUT_CHANNEL.appendLine(
    'Checking version-compare --json -h >/dev/null 2>&1'
    + ' using'
  );
  OUTPUT_CHANNEL.appendLine(pathToScript);
  OUTPUT_CHANNEL.appendLine(`at ${
      new Date().toLocaleTimeString()
    }.\n`
  );

  CHECK_VERSION_COMPARE_JSON_USING(pathToScript).then(
    async versionCompareJsonDoesntWork => {
      const str = versionCompareJsonDoesntWork ?
        'didn\'t work.' : 'worked.';

      OUTPUT_CHANNEL.appendLine(
        'version-compare --json -h >/dev/null 2>&1'
        + ' using'
      );
      OUTPUT_CHANNEL.appendLine(pathToScript);
      OUTPUT_CHANNEL.appendLine(`${str} ${
          new Date().toLocaleTimeString()
        }.\n`
      );

      const reportFailure = () => {
        if (requested) window.showErrorMessage(
          'Checking for Reach updates failed. See ' +
          '"Reach update status" in the Output panel.'
        );
      };

      // The script is missing, or too old to compare versions.
      // Don't offer to replace it; there's a command for that.
      if (versionCompareJsonDoesntWork) return reportFailure();

      let jsonFromVersCompJson: VersionCompareJson = null;
      let outOfDate: boolean = false;

      try {
        jsonFromVersCompJson =
          await VERSION_COMPARE_JSON_USING(
            pathToScript,
            OUTPUT_CHANNEL
          );
        outOfDate = jsonFromVersCompJson !== null &&
          IMAGES_ARE_OUT_OF_DATE(jsonFromVersCompJson);
      } catch (error) {
        OUTPUT_CHANNEL.appendLine(
          'Checking for updates failed. ' +
          `${new Date().toLocaleTimeString()}: ${error}`
        );
        return reportFailure();
      }

      if (!outOfDate) {
        OUTPUT_CHANNEL.appendLine(
          'Reach\'s Docker images are up to date.'
        );
        if (requested) window.showInformationMessage(
          'Reach\'s Docker images are up to date.'
        );
        return;
      }

      const response = await window.showInformationMessage(
        'Updates for Reach\'s Docker images are available;' +
        '\nwould you like to update now?',
        'Yes',
        'No (Esc)',
        HIDE_NOTIFICATION_TEXT
      ).then(response => HANDLE_HIDE_REQUEST(
        response,
        thisExtensionsSettings
      ));

      if (response === 'Yes')
        UPDATE_USING(
          pathToScript,
          jsonFromVersCompJson,
          OUTPUT_CHANNEL
        );
    });
};
