function deface (this)
	if ~hasVolumes(this)
		return;
	end
	createFile(this);

	nul = [0 -1.1 0.98 100];
	M = map(this, 'Structures', isVolume(this.space.structure), 'Collapse', true);
	mat = affine(M(1), regtype="mni");

	d = M.space.numVoxels;
	[i,j,k] = ndgrid(1:d(1),1:d(2),1:d(3));
	nul1 = nul * mat * M.space.matrix;
	msk = nul1(1)*i + nul1(2)*j + nul1(3)*k + nul1(4) < 0;

	for i=1:length(M)
		M.data(msk) = NaN;
	end
end