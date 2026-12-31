function I = image (fname)
	arguments
		fname(1,:)	string
	end

	j = find(~endsWith(fname, [".gii",".nii",".nii.gz"]));
	if ~isempty(j)
		error('Cannot read an image from file ''%s''.', fname(j(1)));
	end

	I = ni.image.nifti.NiftiFile.empty;
	for i=1:length(fname)
		if endsWith(fname(i), ".gii")
			I(i) = ni.image.gifti.GiftiFile(fname(i));
		else
			I(i) = ni.image.nifti.NiftiFile(fname(i));
		end
	end
end
