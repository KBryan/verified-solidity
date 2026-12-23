import { spawn } from 'child_process';
import {
  OutputChannel,
  ProgressLocation,
  ProgressOptions,
  window
} from 'vscode';

/**
 * Updates the Docker images only, never the `reach` script.
 * `update-ide --script` and `reach update` run in the published
 * reach-cli image, which is upstream's: they replace the script
 * with the one from docs.reach.sh.
 */
const ASYNC_UPDATE_USING = (
  pathToScript: string,
  versionCompareJson: VersionCompareJson,
  outputChannel: OutputChannel
): Promise<boolean> => {
  const {
    dockerC, dockerH
  } = versionCompareJson;
  outputChannel.appendLine('dockerC ' + dockerC);
  outputChannel.appendLine('dockerH ' + dockerH);

  const argsArray: string[] = [
    'update-ide',
    `--json=${dockerC}`,
    '--rm-json'
  ];

  return new Promise(resolve => {
    const process = spawn(
      pathToScript, argsArray
    );

    process.on('error', error => {
      console.info('update-ide\'s process', process);
      console.info('update-ide\'s error', error);

      outputChannel.appendLine('error message:');
      outputChannel.appendLine(error.message)
      outputChannel.appendLine('error name:');
      outputChannel.appendLine(error.name)
      outputChannel.appendLine('error stack:');
      outputChannel.appendLine(error.stack);
      outputChannel.appendLine('stdout:');
      outputChannel.appendLine(
        process.stdout.read(
          process.stdout.readableLength
        )
      );
      outputChannel.appendLine('stderr:');
      outputChannel.appendLine(
        process.stderr.read(
          process.stderr.readableLength
        )
      );

      resolve(false);
    });

    process.on('exit', (code, signal) => {
      console.info('update-ide\'s process', process);
      outputChannel.appendLine(
        `\nupdate-ide exited with code ${
          code
        } and signal ${signal}. ` +
        new Date().toLocaleTimeString()
      );

      if (code === 0) {
        return resolve(true);
      }

      outputChannel.appendLine(
        'Updating was unsuccessful. ' +
        new Date().toLocaleTimeString()
      );
      outputChannel.appendLine('stdout:');
      outputChannel.appendLine(
        process.stdout.read(
          process.stdout.readableLength
        )
      );
      outputChannel.appendLine('stderr:');
      outputChannel.appendLine(
        process.stderr.read(
          process.stderr.readableLength
        )
      );

      resolve(false);
    });
  });
};

export default async (
  pathToScript: string,
  jsonFromVersionCompareJson: VersionCompareJson,
  outputChannel: OutputChannel
) => {
  const cancellable: boolean = false;

  const location: ProgressLocation =
    ProgressLocation.Notification;

  const title: string = "Updating Reach's Docker images...";

  const progressOptions: ProgressOptions = {
    cancellable, location, title
  };

  // The actual update logic is here!
  window.withProgress(progressOptions, () =>
    new Promise<boolean>((resolve, reject) => setTimeout(
      async () => {
        if (jsonFromVersionCompareJson) {
          outputChannel.appendLine(
            '\nStarting update... ' +
            new Date().toLocaleTimeString()
          );

          const success = await ASYNC_UPDATE_USING(
            pathToScript,
            jsonFromVersionCompareJson,
            outputChannel
          );

          if (success === false) {
            return resolve(false);
          }

          outputChannel.appendLine(
            'Updating was successful. ' +
            new Date().toLocaleTimeString()
          );

          return resolve(true);
        }

        resolve(false);
      }, 0
    ))
  ).then(success => success &&
    window.showInformationMessage(
      'Reach\'s Docker images are now up to date.', 'Close (Esc)'
    ),
    (reason) => {
      outputChannel.appendLine(
        '\n\n\n\n\n\nUpdating was unsuccessful due to\n'
      );
      outputChannel.appendLine(reason);
      window.showErrorMessage(
        'Updating was unsuccessful due to\n' + reason
      );
    }
  );
};
