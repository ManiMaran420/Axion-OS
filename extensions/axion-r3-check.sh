#!/usr/bin/env bash
# @description Verify the native R3 Mini installation before unmounting the image.
function pre_umount_final_image__999_axion_check() {
	[[ $BOARD == bananapir3mini ]] || exit_with_error "Axion requires the R3 Mini"
	python3 "$SRC/firmware/r3mini/stack/clock-menu.py" "${MOUNT:?}" || exit_with_error "Axion clock menu failed"
	python3 "$SRC/firmware/r3mini/stack/check-image.py" "${MOUNT:?}" || exit_with_error "Axion image verification failed"
}
