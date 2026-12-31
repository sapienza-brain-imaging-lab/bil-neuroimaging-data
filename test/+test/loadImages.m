function loadImages
	p = fullfile(fileparts(fileparts(mfilename('fullpath'))), 'test-data');

	loadImage(fullfile(p, 'anat.nii.gz'));
	loadImage(fullfile(p, 'funcnifti.nii.gz'));

	loadImage(fullfile(p, 'funcgifti.gii'));
	loadImage(fullfile(p, 'labelgifti.label.gii'));
	loadImage(fullfile(p, 'shapegifti.shape.gii'));
	loadImage(fullfile(p, 'surface.surf.gii'));

	loadImage(fullfile(p, 'funccifti.dtseries.nii'));
	loadImage(fullfile(p, 'labelcifti.dlabel.nii'));
	loadImage(fullfile(p, 'shapecifti.dscalar.nii'));
end

function loadImage (fileName)
	I = ni.load.image(fileName);
	if I.format == "NIFTI"
		d = I.data(:);
		D = I.dataset;
	else
		M = I.matrix;
		d = M(1).data(:);
		D = I.dataset;
	end
end