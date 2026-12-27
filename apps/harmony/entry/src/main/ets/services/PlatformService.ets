import { common, Want } from '@kit.AbilityKit';
import { deviceInfo, pasteboard } from '@kit.BasicServicesKit';
import { camera, cameraPicker } from '@kit.CameraKit';
import { fileIo, fileUri, picker } from '@kit.CoreFileKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { uniformTypeDescriptor } from '@kit.ArkData';
import { scanBarcode, scanCore } from '@kit.ScanKit';
import { systemShare } from '@kit.ShareKit';
import { filePreview } from '@kit.PreviewKit';
import { IncomingSharePayload, PickedFile } from '../model/Types';
import { guessMimeTypeFromName, sanitizeFileName } from '../model/Formatters';

export function getHarmonyDeviceName(): string {
  const marketName = deviceInfo.marketName;
  if (marketName && marketName.length > 0) {
    return marketName;
  }
  const model = deviceInfo.productModel;
  if (model && model.length > 0) {
    return model;
  }
  return 'HarmonyOS Device';
}

export async function scanQrCode(context: common.Context): Promise<string | null> {
  const options: scanBarcode.ScanOptions = {
    scanTypes: [scanCore.ScanType.QR_CODE],
    enableMultiMode: false,
    enableAlbum: true,
  };
  const result = await scanBarcode.startScanForResult(context, options);
  if (result && result.originalValue && result.originalValue.length > 0) {
    return result.originalValue;
  }
  return null;
}

export async function pickDocuments(
  context: common.Context,
  maxSelectNumber: number = 20
): Promise<PickedFile[]> {
  const docPicker = new picker.DocumentViewPicker(context);
  const options = new picker.DocumentSelectOptions();
  options.maxSelectNumber = maxSelectNumber;
  const uris = await docPicker.select(options);
  const files: PickedFile[] = [];
  for (let i = 0; i < uris.length; i++) {
    const uri = uris[i];
    const name = extractNameFromUri(uri, `file_${i + 1}`);
    files.push({
      uri,
      name,
      mimeType: guessMimeTypeFromName(name),
    });
  }
  return files;
}

export async function pickPhotos(
  maxSelectNumber: number = 20
): Promise<PickedFile[]> {
  const photoPicker = new photoAccessHelper.PhotoViewPicker();
  const options = new photoAccessHelper.PhotoSelectOptions();
  options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
  options.maxSelectNumber = maxSelectNumber;
  const result = await photoPicker.select(options);
  const files: PickedFile[] = [];
  const uris = result.photoUris || [];
  for (let i = 0; i < uris.length; i++) {
    const uri = uris[i];
    const name = extractNameFromUri(uri, `image_${Date.now()}_${i + 1}.jpg`);
    files.push({
      uri,
      name,
      mimeType: guessMimeTypeFromName(name) === 'application/octet-stream'
        ? 'image/jpeg'
        : guessMimeTypeFromName(name),
    });
  }
  return files;
}

export async function capturePhoto(context: common.Context): Promise<PickedFile | null> {
  const profile: cameraPicker.PickerProfile = {
    cameraPosition: camera.CameraPosition.CAMERA_POSITION_BACK,
  };
  const result = await cameraPicker.pick(
    context,
    [cameraPicker.PickerMediaType.PHOTO],
    profile
  );
  if (result.resultCode === 0 && result.resultUri && result.resultUri.length > 0) {
    const name = extractNameFromUri(result.resultUri, `photo_${Date.now()}.jpg`);
    return {
      uri: result.resultUri,
      name,
      mimeType: 'image/jpeg',
    };
  }
  return null;
}

export async function copyTextToClipboard(text: string): Promise<void> {
  const board = pasteboard.getSystemPasteboard();
  const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
  await board.setData(data);
}

export async function readTextFromClipboard(): Promise<string | null> {
  const board = pasteboard.getSystemPasteboard();
  const data = await board.getData();
  const text = data.getPrimaryText();
  if (text && text.length > 0) {
    return text;
  }
  return null;
}

export function resolveUtdForFile(fileName: string, mimeType?: string | null): string {
  const dotIdx = fileName.lastIndexOf('.');
  if (dotIdx >= 0 && dotIdx < fileName.length - 1) {
    const ext = fileName.slice(dotIdx);
    const byExt = uniformTypeDescriptor.getUniformDataTypeByFilenameExtension(ext);
    if (byExt) {
      return byExt;
    }
  }
  if (mimeType) {
    const byMime = uniformTypeDescriptor.getUniformDataTypeByMIMEType(mimeType);
    if (byMime) {
      return byMime;
    }
  }
  return uniformTypeDescriptor.UniformDataType.FILE;
}

export async function shareLocalFile(
  context: common.UIAbilityContext,
  localPath: string,
  fileName: string,
  mimeType?: string | null
): Promise<void> {
  const uri = fileUri.getUriFromPath(localPath);
  const utd = resolveUtdForFile(fileName, mimeType);
  const record: systemShare.SharedRecord = {
    utd,
    uri,
    title: fileName,
  };
  const data = new systemShare.SharedData(record);
  const controller = new systemShare.ShareController(data);
  await controller.show(context, {
    previewMode: systemShare.SharePreviewMode.DEFAULT,
    selectionMode: systemShare.SelectionMode.SINGLE,
  });
}

export async function shareTextOrLink(
  context: common.UIAbilityContext,
  content: string,
  title: string
): Promise<void> {
  const isUrl = content.startsWith('http://') || content.startsWith('https://');
  const utd = isUrl
    ? uniformTypeDescriptor.UniformDataType.HYPERLINK
    : uniformTypeDescriptor.UniformDataType.PLAIN_TEXT;
  const record: systemShare.SharedRecord = {
    utd,
    content,
    title,
  };
  const data = new systemShare.SharedData(record);
  const controller = new systemShare.ShareController(data);
  await controller.show(context, {
    previewMode: systemShare.SharePreviewMode.DEFAULT,
    selectionMode: systemShare.SelectionMode.SINGLE,
  });
}

export async function previewLocalFile(
  context: common.Context,
  localPath: string,
  fileName: string,
  mimeType?: string | null
): Promise<void> {
  const uri = fileUri.getUriFromPath(localPath);
  const resolvedMime = mimeType || guessMimeTypeFromName(fileName);
  const info: filePreview.PreviewInfo = {
    title: fileName,
    uri,
    mimeType: resolvedMime,
  };
  await filePreview.openPreview(context, info);
}

export async function saveLocalFileToUserPicker(
  context: common.Context,
  localPath: string,
  fileName: string
): Promise<boolean> {
  const docPicker = new picker.DocumentViewPicker(context);
  const saveOptions = new picker.DocumentSaveOptions();
  saveOptions.newFileNames = [sanitizeFileName(fileName)];
  const savedUris = await docPicker.save(saveOptions);
  if (!savedUris || savedUris.length === 0) {
    return false;
  }
  const targetUri = savedUris[0];
  let srcFile: fileIo.File | null = null;
  let dstFile: fileIo.File | null = null;
  try {
    srcFile = fileIo.openSync(localPath, fileIo.OpenMode.READ_ONLY);
    dstFile = fileIo.openSync(
      targetUri,
      fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC | fileIo.OpenMode.CREATE
    );
    const buffer = new ArrayBuffer(256 * 1024);
    let offset = 0;
    while (true) {
      const readLen = fileIo.readSync(srcFile.fd, buffer, { offset });
      if (readLen <= 0) {
        break;
      }
      if (readLen === buffer.byteLength) {
        fileIo.writeSync(dstFile.fd, buffer);
      } else {
        fileIo.writeSync(dstFile.fd, buffer.slice(0, readLen));
      }
      offset += readLen;
    }
    return true;
  } finally {
    if (srcFile) {
      try {
        fileIo.closeSync(srcFile.fd);
      } catch {
        // ignore
      }
    }
    if (dstFile) {
      try {
        fileIo.closeSync(dstFile.fd);
      } catch {
        // ignore
      }
    }
  }
}

export async function readIncomingSystemShare(want: Want): Promise<IncomingSharePayload | null> {
  try {
    const shared = await systemShare.getSharedData(want);
    const records = shared.getRecords();
    const files: PickedFile[] = [];
    const textParts: string[] = [];
    for (let i = 0; i < records.length; i++) {
      const rec = records[i];
      if (rec.uri && rec.uri.length > 0) {
        const name = rec.title && rec.title.length > 0
          ? sanitizeFileName(rec.title)
          : extractNameFromUri(rec.uri, `shared_${i + 1}`);
        files.push({
          uri: rec.uri,
          name,
          mimeType: guessMimeTypeFromName(name),
        });
      } else if (rec.content && rec.content.length > 0) {
        textParts.push(rec.content);
      }
    }
    if (files.length === 0 && textParts.length === 0) {
      return null;
    }
    return {
      text: textParts.length > 0 ? textParts.join('\n') : undefined,
      files,
    };
  } catch {
    return null;
  }
}

export function extractNameFromUri(uri: string, fallback: string): string {
  try {
    const decoded = decodeURIComponent(uri);
    const clean = decoded.split('?')[0];
    const slashIdx = clean.lastIndexOf('/');
    const candidate = slashIdx >= 0 ? clean.slice(slashIdx + 1) : clean;
    if (candidate && candidate.length > 0) {
      return sanitizeFileName(candidate);
    }
  } catch {
    // ignore
  }
  return sanitizeFileName(fallback);
}
