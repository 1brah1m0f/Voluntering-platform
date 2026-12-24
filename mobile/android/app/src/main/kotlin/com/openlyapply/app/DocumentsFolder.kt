package com.openlyapply.app

import android.database.Cursor
import android.database.MatrixCursor
import android.os.CancellationSignal
import android.os.ParcelFileDescriptor
import android.provider.DocumentsContract.Document
import android.provider.DocumentsContract.Root
import android.provider.DocumentsProvider
import android.webkit.MimeTypeMap
import java.io.File
import java.io.FileNotFoundException

/**
 * Shows the person's documents ("Sənədlərim") as a folder in the phone's own file chooser, so a form
 * in the browser can take them from there. Other apps get only the file the person picks: Android
 * lets nobody but the chooser ask (MANAGE_DOCUMENTS), and nothing can be changed from outside.
 */
class DocumentsFolder : DocumentsProvider() {
    companion object {
        const val AUTHORITY = "com.openlyapply.app.documents"
        private const val TOP = "openly"
        private val ROOT = arrayOf(Root.COLUMN_ROOT_ID, Root.COLUMN_DOCUMENT_ID, Root.COLUMN_TITLE, Root.COLUMN_SUMMARY, Root.COLUMN_ICON, Root.COLUMN_FLAGS)
        private val DOCUMENT = arrayOf(
            Document.COLUMN_DOCUMENT_ID, Document.COLUMN_DISPLAY_NAME, Document.COLUMN_MIME_TYPE,
            Document.COLUMN_SIZE, Document.COLUMN_LAST_MODIFIED, Document.COLUMN_FLAGS,
        )

        fun idOf(name: String) = "$TOP/$name"
        fun typeOf(name: String): String =
            MimeTypeMap.getSingleton().getMimeTypeFromExtension(name.substringAfterLast('.', "").lowercase()) ?: "application/octet-stream"
    }

    private val folder get() = File(context!!.filesDir, "documents")

    override fun onCreate() = true

    override fun queryRoots(projection: Array<out String>?): Cursor {
        val cursor = MatrixCursor(projection ?: ROOT)
        if (folder.list().isNullOrEmpty()) return cursor
        cursor.newRow()
            .add(Root.COLUMN_ROOT_ID, TOP)
            .add(Root.COLUMN_DOCUMENT_ID, TOP)
            .add(Root.COLUMN_TITLE, "Openly")
            .add(Root.COLUMN_SUMMARY, "Sənədlərim")
            .add(Root.COLUMN_ICON, R.mipmap.ic_launcher)
            .add(Root.COLUMN_FLAGS, Root.FLAG_LOCAL_ONLY)
        return cursor
    }

    override fun queryDocument(documentId: String, projection: Array<out String>?): Cursor {
        val cursor = MatrixCursor(projection ?: DOCUMENT)
        if (documentId == TOP) {
            cursor.newRow()
                .add(Document.COLUMN_DOCUMENT_ID, TOP)
                .add(Document.COLUMN_DISPLAY_NAME, "Openly")
                .add(Document.COLUMN_MIME_TYPE, Document.MIME_TYPE_DIR)
                .add(Document.COLUMN_FLAGS, 0)
        } else {
            addFile(cursor, find(documentId))
        }
        return cursor
    }

    override fun queryChildDocuments(parentDocumentId: String, projection: Array<out String>?, sortOrder: String?): Cursor {
        val cursor = MatrixCursor(projection ?: DOCUMENT)
        folder.listFiles()?.filter { it.isFile }?.sortedBy { it.name }?.forEach { addFile(cursor, it) }
        return cursor
    }

    override fun openDocument(documentId: String, mode: String, signal: CancellationSignal?): ParcelFileDescriptor {
        if (mode != "r") throw FileNotFoundException("Read only")
        return ParcelFileDescriptor.open(find(documentId), ParcelFileDescriptor.MODE_READ_ONLY)
    }

    private fun addFile(cursor: MatrixCursor, file: File) {
        cursor.newRow()
            .add(Document.COLUMN_DOCUMENT_ID, idOf(file.name))
            .add(Document.COLUMN_DISPLAY_NAME, file.name)
            .add(Document.COLUMN_MIME_TYPE, typeOf(file.name))
            .add(Document.COLUMN_SIZE, file.length())
            .add(Document.COLUMN_LAST_MODIFIED, file.lastModified())
            .add(Document.COLUMN_FLAGS, 0)
    }

    /** Only a file directly in the folder: a name with a path in it finds nothing. */
    private fun find(documentId: String): File =
        folder.listFiles()?.firstOrNull { it.isFile && idOf(it.name) == documentId } ?: throw FileNotFoundException(documentId)
}
