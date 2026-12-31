function S = surface (fname, varargin)
	if isa(fname, 'ni.space.surface.Mesh')
		S = fname;
	elseif isa(fname, 'ni.image.ImageFile')
		S = fname.surface(varargin{:});
	elseif isa(fname, 'ni.spm12.surfref')
		S = mesh(fname);
	else
		S = ni.load.image(fname);
		if isempty(S)
			S = ni.space.surface.Mesh.empty;
		else
			S = S.surface(varargin{:});
		end
	end
end
